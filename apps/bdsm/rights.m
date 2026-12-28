#import <Foundation/Foundation.h>
#include <CommonCrypto/CommonDigest.h>
#include <sys/stat.h>
#include "worker.h"

// Format 006, shared/macos/{LocalPath,Reservations}.swift. The receipt is
// for a physical path. Neither a matching inode alone nor the same spelling
// under another parent protects the slot where work will resume.
NSString *opaque(NSString *value) {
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
        if (leaf && opened) {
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
static bool covers(Number download, sqlite3_value *job_owner, NSDictionary *required) {
    @autoreleasepool {
        if (!required.count) return false;
        sqlite3_stmt *s = NULL;
        const char *query = job_owner
            ? "SELECT owner,resource,access FROM reservations WHERE download=? AND owner=?"
            : "SELECT owner,resource,access FROM reservations WHERE download=? ORDER BY owner";
        if (sqlite3_prepare_v2(store, query, -1, &s, NULL)) return false;
        if (sqlite3_bind_int64(s, 1, download) ||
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

bool protects_work(Number download, const char *path, const struct stat *opened) {
    @autoreleasepool {
        return covers(download, NULL, required_rights(path, opened, true));
    }
}

// Each unfinished job, including a paused one, must retain its own read
// rights over the final source. Resolve the physical path once per artifact.
bool protects_sources(Number artifact, Number download, const char *path, const struct stat *opened) {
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
                if (!owner || !covers(download, owner, required)) break;
            }
        }
        sqlite3_finalize(jobs);
        return rc == SQLITE_DONE;
    }
}

#import "public.h"
#include <errno.h>
#include <unistd.h>

// After rename the same inode is at the other leaf. Both name slots stay
// exclusive throughout. Derive a missing slot from its physical parent.
NSDictionary *public_rights(NSString *work, NSString *final, struct stat *file) {
    struct stat st;
    BOOL moved = lstat(work.fileSystemRepresentation, &st) != 0;
    if (moved && errno != ENOENT) return nil;
    NSString *present = moved ? final : work, *absent = moved ? work : final;
    // A rival at the destination does not invalidate the original slot key.
    // Publication checks occupancy separately under this same registry lock.
    if (moved && (!lstat(absent.fileSystemRepresentation, &st) || errno != ENOENT)) return nil;
    NSMutableDictionary *rights = [required_rights(present.fileSystemRepresentation, file, true) mutableCopy];
    if (!rights) return nil;
    NSString *parent = absent.stringByDeletingLastPathComponent;
    NSDictionary *ancestors = required_rights(parent.fileSystemRepresentation, NULL, false);
    if (!ancestors) return nil;
    [rights addEntriesFromDictionary:ancestors];
    NSString *volume = nil;
    if (lstat(parent.fileSystemRepresentation, &st) ||
        ![[NSURL fileURLWithPath:parent] getResourceValue:&volume forKey:NSURLVolumeUUIDStringKey error:nil] ||
        !volume.length) return nil;
    NSString *key = opaque([NSString stringWithFormat:@"object:%@:%llu", volume, st.st_ino]);
    NSString *name = [absent.lastPathComponent stringByFoldingWithOptions:NSCaseInsensitiveSearch
                                                                 locale:[NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"]];
    rights[opaque([NSString stringWithFormat:@"slot:%@:%@", key, name.decomposedStringWithCanonicalMapping])] = @1;
    return rights;
}

sqlite3 *lock_registry(bool provision) {
    const char *dir = testing ? "shared" : "../org.blood.reservations";
    struct stat st;
    if (provision && mkdir(dir, 0700) && errno != EEXIST) return NULL;
    if (lstat(dir, &st) || !S_ISDIR(st.st_mode) || st.st_uid != geteuid() || (st.st_mode & 077)) return NULL;
    char path[PATH_MAX];
    snprintf(path, sizeof path, "%s/rights.sqlite", dir);
    bool fresh = lstat(path, &st) != 0;
    if (fresh ? (!provision || errno != ENOENT || scalar("SELECT count(*) FROM reservations") != 0)
              : (!S_ISREG(st.st_mode) || st.st_nlink != 1 || st.st_uid != geteuid())) return NULL;
    sqlite3 *db = NULL;
    int flags = SQLITE_OPEN_NOFOLLOW | SQLITE_OPEN_READWRITE | (fresh ? SQLITE_OPEN_CREATE : 0);
    if (sqlite3_open_v2(path, &db, flags, NULL) || sqlite3_busy_timeout(db, 1500) ||
        sqlite3_exec(db, "PRAGMA synchronous=FULL;BEGIN IMMEDIATE", NULL, NULL, NULL) ||
        (fresh && sqlite3_exec(db, "CREATE TABLE marker(resource TEXT, owner TEXT, generation INTEGER NOT NULL,"
            "access INTEGER NOT NULL, format INTEGER NOT NULL, PRIMARY KEY(resource, owner)) STRICT;"
            "CREATE INDEX by_owner ON marker(owner);COMMIT;BEGIN IMMEDIATE", NULL, NULL, NULL))) {
        sqlite3_close(db);
        return NULL;
    }
    return db;
}

bool apply_rights(sqlite3 *db, Number download, NSString *owner, NSDictionary *rights) {
    if (!db || !rights.count) return false;
    for (NSString *key in rights) {
        int mode = [rights[key] intValue];
        char *sql = sqlite3_mprintf("INSERT INTO marker SELECT %Q,%Q,1,%d,1 WHERE NOT EXISTS("
            "SELECT 1 FROM marker WHERE resource=%Q AND (%d OR access!=0 OR format!=1 OR generation<=0 OR length(owner)!=36))",
            key.UTF8String, owner.UTF8String, mode, key.UTF8String, mode);
        bool ok = sql && !sqlite3_exec(db, sql, NULL, NULL, NULL) && sqlite3_changes(db) == 1;
        sqlite3_free(sql);
        if (!ok) return false;
        sql = sqlite3_mprintf("INSERT INTO reservations VALUES(%lld,%Q,1,%Q,%d)",
                              download, owner.UTF8String, key.UTF8String, mode);
        ok = sql && execute(sql);
        sqlite3_free(sql);
        if (!ok) return false;
    }
    return true;
}

bool release_rights(Number download, NSString *owner) {
    sqlite3 *db = lock_registry(false);
    if (!db) return false;
    // Compare this owner's complete durable receipt before releasing anything.
    // Zero markers is valid only for a retry after the registry commit.
    sqlite3_stmt *remote = NULL, *local = NULL;
    bool valid = !sqlite3_prepare_v2(db, "SELECT resource,access,generation,format FROM marker "
        "WHERE owner=? ORDER BY resource", -1, &remote, NULL) &&
        !sqlite3_prepare_v2(store, "SELECT resource,access,generation FROM reservations WHERE owner=? "
        "AND download=? ORDER BY resource", -1, &local, NULL) &&
        !sqlite3_bind_text(remote, 1, owner.UTF8String, -1, SQLITE_TRANSIENT) &&
        !sqlite3_bind_text(local, 1, owner.UTF8String, -1, SQLITE_TRANSIENT) &&
        !sqlite3_bind_int64(local, 2, download);
    if (valid) {
        int rc = sqlite3_step(remote);
        bool empty = rc == SQLITE_DONE;
        int rows = 0, next;
        while ((next = sqlite3_step(local)) == SQLITE_ROW) {
            rows++;
            if (empty) continue;
            if (rc != SQLITE_ROW || sqlite3_column_bytes(remote, 0) != 64 ||
                sqlite3_column_bytes(local, 0) != 64 ||
                memcmp(sqlite3_column_text(remote, 0), sqlite3_column_text(local, 0), 64) ||
                sqlite3_column_int(remote, 1) != sqlite3_column_int(local, 1) ||
                sqlite3_column_int64(remote, 2) != 1 || sqlite3_column_int64(local, 2) != 1 ||
                sqlite3_column_int64(remote, 3) != 1) break;
            rc = sqlite3_step(remote);
        }
        valid = rows && next == SQLITE_DONE && rc == SQLITE_DONE;
    }
    sqlite3_finalize(remote);
    sqlite3_finalize(local);
    if (!valid) {
        sqlite3_close(db);
        return false;
    }
    char *sql = sqlite3_mprintf("DELETE FROM marker WHERE owner=%Q AND generation=1 AND format=1", owner.UTF8String);
    bool ok = sql && !sqlite3_exec(db, sql, NULL, NULL, NULL);
    sqlite3_free(sql);
    if (ok) ok = !sqlite3_exec(db, "COMMIT", NULL, NULL, NULL);
    sqlite3_close(db);
    if (!ok) return false;
    test_stop("released");
    sql = sqlite3_mprintf("BEGIN IMMEDIATE; DELETE FROM reservations WHERE download=%lld AND owner=%Q;"
                          "UPDATE public_files SET released=1 WHERE download=%lld; COMMIT",
                          download, owner.UTF8String, download);
    ok = sql && execute(sql);
    sqlite3_free(sql);
    return ok;
}
