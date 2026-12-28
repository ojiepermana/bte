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

static NSDictionary *required_rights(const char *path, const struct stat *opened) {
    NSString *relative = [NSString stringWithUTF8String:path];
    if (!relative) return nil;
    NSString *root = NSFileManager.defaultManager.currentDirectoryPath;
    NSString *full = [root stringByAppendingFormat:@"/%@", relative];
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
            rights[opaque(slot)] = @(leaf);
        }
        parent = opaque([NSString stringWithFormat:@"object:%@:%llu", volume, info.st_ino]);
        rights[parent] = @(leaf);
    }
    return rights;
}

// Require one owner to cover all ancestors (read or stronger), and both
// the file and its final slot exclusively. The full receipt, including any
// extra rights, must independently agree with the shared marker registry.
bool protects_work(Number download, const char *path, const struct stat *opened) {
    @autoreleasepool {
        NSDictionary *required = required_rights(path, opened);
        if (!required.count) return false;
        sqlite3_stmt *s = NULL;
        if (sqlite3_prepare_v2(store, "SELECT owner,resource,access FROM reservations "
                "WHERE download=? ORDER BY owner", -1, &s, NULL)) return false;
        sqlite3_bind_int64(s, 1, download);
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
