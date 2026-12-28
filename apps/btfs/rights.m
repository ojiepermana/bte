#import <Foundation/Foundation.h>
#include <CommonCrypto/CommonDigest.h>
#include <sys/stat.h>
#include "panels.h"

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

NSString *fold_name(NSString *name) {
    NSString *folded = [name stringByFoldingWithOptions:NSCaseInsensitiveSearch
                                               locale:[NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"]];
    return folded.decomposedStringWithCanonicalMapping;
}

static NSDictionary *required_rights(const char *path, const struct stat *opened, bool exclusive) {
    NSString *full = [NSString stringWithUTF8String:path];
    if (!full) return nil;
    if (*path != '/') {
        NSString *root = NSFileManager.defaultManager.currentDirectoryPath;
        full = [root stringByAppendingFormat:@"/%@", full];
    }
    NSArray *parts = [[full substringFromIndex:1] componentsSeparatedByString:@"/"];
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
            NSString *slot = [NSString stringWithFormat:@"slot:%@:%@", parent, fold_name(name)];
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

NSDictionary *copy_claims(NSString *source, struct stat *input, NSString *part,
                          struct stat *output, NSString *target) {
    NSMutableDictionary *rights = [required_rights(source.fileSystemRepresentation, input, false) mutableCopy];
    NSDictionary *work = part ? required_rights(part.fileSystemRepresentation, output, true)
                              : required_rights(target.stringByDeletingLastPathComponent.fileSystemRepresentation, NULL, false);
    if (!rights || !work) return nil;
    [rights addEntriesFromDictionary:work];
    NSString *parent = target.stringByDeletingLastPathComponent;
    NSString *volume = nil;
    struct stat st;
    if (lstat(parent.fileSystemRepresentation, &st) ||
        ![[NSURL fileURLWithPath:parent] getResourceValue:&volume forKey:NSURLVolumeUUIDStringKey error:nil] ||
        !volume.length) return nil;
    NSString *key = opaque([NSString stringWithFormat:@"object:%@:%llu", volume, st.st_ino]);
    rights[opaque([NSString stringWithFormat:@"slot:%@:%@", key, fold_name(target.lastPathComponent)])] = @1;
    return rights;
}

sqlite3 *copy_registry(bool provision) {
    const char *dir = testing ? "shared" : "../org.blood.reservations";
    struct stat st;
    if (provision && mkdir(dir, 0700) && errno != EEXIST) return NULL;
    if (lstat(dir, &st) || !S_ISDIR(st.st_mode) || st.st_uid != geteuid() || (st.st_mode & 077)) return NULL;
    char path[PATH_MAX];
    snprintf(path, sizeof path, "%s/rights.sqlite", dir);
    bool fresh = lstat(path, &st) != 0;
    if (fresh ? (!provision || errno != ENOENT || scalar("SELECT count(*) FROM reservations") != 0 ||
                 scalar("SELECT count(*) FROM local_copies WHERE claims IS NOT NULL") != 0)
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

// A missing registry is normal before the first reservation. Simulation must
// neither provision it nor repair missing evidence from a prior operation.
bool claims_available(NSDictionary *required, sqlite3 *db, NSString *owner) {
    if (!required.count) return false;
    bool own = db == NULL;
    if (own) {
        const char *dir = testing ? "shared" : "../org.blood.reservations";
        char path[PATH_MAX];
        snprintf(path, sizeof path, "%s/rights.sqlite", dir);
        struct stat st;
        if (!lstat(dir, &st) && (!S_ISDIR(st.st_mode) || st.st_uid != geteuid() || (st.st_mode & 077))) return false;
        if (lstat(path, &st)) return errno == ENOENT && scalar("SELECT count(*) FROM reservations") == 0 &&
            scalar("SELECT count(*) FROM local_copies WHERE claims IS NOT NULL") == 0;
        if (!S_ISREG(st.st_mode) || st.st_uid != geteuid() || st.st_nlink != 1 ||
            sqlite3_open_v2(path, &db, SQLITE_OPEN_READONLY | SQLITE_OPEN_NOFOLLOW, NULL) ||
            sqlite3_exec(db, "BEGIN", NULL, NULL, NULL)) {
            sqlite3_close(db);
            return false;
        }
    }
    sqlite3_stmt *s = NULL;
    bool ok = !sqlite3_prepare_v2(db, "SELECT 1 FROM marker WHERE resource=? AND owner IS NOT ? "
        "AND (? OR access!=0 OR format!=1 OR generation<=0 OR length(owner)!=36)", -1, &s, NULL);
    for (NSString *key in required) {
        if (!ok || sqlite3_reset(s) || sqlite3_bind_text(s, 1, key.UTF8String, -1, SQLITE_TRANSIENT) ||
            sqlite3_bind_text(s, 2, owner.UTF8String, -1, SQLITE_TRANSIENT) ||
            sqlite3_bind_int(s, 3, [required[key] intValue]) || sqlite3_step(s) != SQLITE_DONE) {
            ok = false;
            break;
        }
    }
    sqlite3_finalize(s);
    if (own) sqlite3_close(db);
    return ok;
}

// The writer transaction excludes new claims throughout one synchronous effect.
// Existing objects need exclusive access to both their identity and old slot.
NSDictionary *mutation_claims(NSString *parent, NSString *old, struct stat *file, NSString *name) {
    NSString *path = old ? [parent stringByAppendingPathComponent:old] : parent;
    NSMutableDictionary *keys = [required_rights(path.fileSystemRepresentation, file, old != nil) mutableCopy];
    if (!keys || !name) return keys;
    struct stat st;
    NSString *volume = nil;
    if (lstat(parent.fileSystemRepresentation, &st) || !S_ISDIR(st.st_mode) ||
        ![[NSURL fileURLWithPath:parent] getResourceValue:&volume forKey:NSURLVolumeUUIDStringKey error:nil] ||
        !volume.length) return nil;
    NSString *object = opaque([NSString stringWithFormat:@"object:%@:%llu", volume, st.st_ino]);
    keys[opaque([NSString stringWithFormat:@"slot:%@:%@", object, fold_name(name)])] = @1;
    return keys;
}
