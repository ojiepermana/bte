#import <Foundation/Foundation.h>
#include <CommonCrypto/CommonDigest.h>
#include <sys/stat.h>
#include "worker.h"

// Format 006, shared/macos/{LocalPath,Reservations}.swift. The receipt is
// for a physical path. Neither a matching inode alone nor the same spelling
// under another parent protects the slot where work will resume.
static NSString *opaque(NSString *value) {
    NSData *data = [value dataUsingEncoding:NSUTF8StringEncoding];
    unsigned char digest[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(data.bytes, (CC_LONG)data.length, digest);
    char hex[sizeof digest * 2 + 1];
    for (size_t i = 0; i < sizeof digest; ++i) snprintf(hex + 2 * i, 3, "%02x", digest[i]);
    return [NSString stringWithUTF8String:hex];
}

static NSDictionary *required_rights(const char *path, const struct stat *opened, bool exclusive) {
    NSString *full = [NSString stringWithUTF8String:path];
    if (!full) return nil;
    if (*path != '/') {
        NSString *root = NSFileManager.defaultManager.currentDirectoryPath;
        full = [root stringByAppendingFormat:@"/%@", full];
    }
    NSArray *parts = [[full substringFromIndex:1] componentsSeparatedByString:@"/"];
    NSLocale *locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    NSMutableDictionary *rights = [NSMutableDictionary new];
    NSString *current = @"", *parent = nil;
    for (NSUInteger i = 0; i < parts.count; ++i) {
        NSString *name = parts[i];
        if (!name.length || [name isEqual:@"."] || [name isEqual:@".."] ||
            [name lengthOfBytesUsingEncoding:NSUTF8StringEncoding] > 255) return nil;
        current = [current stringByAppendingFormat:@"/%@", name];
        struct stat info;
        if (lstat(current.fileSystemRepresentation, &info)) return nil;
        BOOL leaf = i + 1 == parts.count;
        if (leaf) {
            if (!S_ISREG(info.st_mode) || info.st_dev != opened->st_dev ||
                info.st_ino != opened->st_ino) return nil;
        } else if (!S_ISDIR(info.st_mode)) return nil;
        NSString *volume = nil;
        if (![[NSURL fileURLWithPath:current] getResourceValue:&volume
                forKey:NSURLVolumeUUIDStringKey error:nil] || !volume.length) return nil;
        if (parent) {
            NSString *folded = [name stringByFoldingWithOptions:NSCaseInsensitiveSearch locale:locale];
            NSString *slot = [NSString stringWithFormat:@"slot:%@:%@", parent,
                               folded.decomposedStringWithCanonicalMapping];
            rights[opaque(slot)] = @(leaf && exclusive);
        }
        parent = opaque([NSString stringWithFormat:@"object:%@:%llu", volume, info.st_ino]);
        rights[parent] = @(leaf && exclusive);
    }
    return rights;
}

// Never pool rights across owners. check_rights separately verifies each
// complete receipt and its reservation generation against the 006 registry.
static bool covers(Number transfer, sqlite3_value *job_owner, NSDictionary *required) {
    @autoreleasepool {
        if (!required.count) return false;
        sqlite3_stmt *s = NULL;
        const char *query = job_owner
            ? "SELECT owner,resource,access FROM reservations WHERE transfer=? AND owner=?"
            : "SELECT owner,resource,access FROM reservations WHERE transfer=?1 AND owner=(SELECT holder FROM transfers WHERE id=?1)";
        if (sqlite3_prepare_v2(store, query, -1, &s, NULL)) return false;
        if (sqlite3_bind_int64(s, 1, transfer) ||
            (job_owner && sqlite3_bind_value(s, 2, job_owner))) {
            sqlite3_finalize(s);
            return false;
        }
        NSString *owner = nil;
        NSMutableDictionary *missing = nil;
        bool covered = false;
        while (sqlite3_step(s) == SQLITE_ROW) {
            NSString *next = [NSString stringWithUTF8String:(const char *)sqlite3_column_text(s, 0)];
            NSString *key = [NSString stringWithUTF8String:(const char *)sqlite3_column_text(s, 1)];
            if (!next || !key) break;
            if (![next isEqual:owner]) {
                owner = next;
                missing = [required mutableCopy];
            }
            if (sqlite3_column_int(s, 2) >= [missing[key] intValue]) [missing removeObjectForKey:key];
            if (!missing.count) {
                covered = true;
                break;
            }
        }
        sqlite3_finalize(s);
        return covered;
    }
}

bool protects_work(Number transfer, const char *path, const struct stat *opened) {
    @autoreleasepool {
        return covers(transfer, NULL, required_rights(path, opened, true));
    }
}

// Each unfinished job, including a paused one, must retain its own read
// rights over the final source. Resolve the physical path once per artifact.
bool protects_sources(Number artifact, Number transfer, const char *path, const struct stat *opened) {
    @autoreleasepool {
        sqlite3_stmt *jobs = NULL;
        if (sqlite3_prepare_v2(store, "SELECT j.owner FROM jobs j JOIN plans p ON p.id=j.plan "
                "WHERE p.artifact=? AND j.state!='done'", -1, &jobs, NULL)) return false;
        NSDictionary *required = nil;
        int rc = sqlite3_bind_int64(jobs, 1, artifact);
        if (rc == SQLITE_OK) {
            while ((rc = sqlite3_step(jobs)) == SQLITE_ROW) {
                if (!required) required = required_rights(path, opened, false);
                sqlite3_value *owner = sqlite3_column_value(jobs, 0);
                if (!owner || !covers(transfer, owner, required)) break;
            }
        }
        sqlite3_finalize(jobs);
        return rc == SQLITE_DONE;
    }
}
