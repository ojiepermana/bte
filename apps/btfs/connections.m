#import "panels.h"
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>

static NSString *physical(int fd) {
    char path[PATH_MAX];
    if (fcntl(fd, F_GETPATH, path)) return nil;
    return [NSString stringWithUTF8String:path];
}

static BOOL within(NSString *path, NSString *root) {
    return [path isEqual:root] || [path hasPrefix:[root stringByAppendingString:@"/"]];
}

// Resolve each path from the open directory. A renamed protected folder
// must not silently fall back to manual access at its new location.
NSDictionary *policy(int fd) {
    NSString *path = physical(fd);
    if (!path) return nil;
    NSMutableSet *parents = [NSMutableSet new];
    int current = dup(fd);
    for (;;) {
        struct stat st, up;
        if (fstat(current, &st) || fstatat(current, "..", &up, 0)) {
            if (current >= 0) close(current);
            return nil;
        }
        [parents addObject:@[@(st.st_dev), @(st.st_ino)]];
        if (st.st_ino == up.st_ino && st.st_dev == up.st_dev) break;
        int next = openat(current, "..", O_SEARCH | O_DIRECTORY | O_CLOEXEC);
        close(current);
        current = next;
    }
    close(current);
    sqlite3_stmt *s = NULL;
    if (sqlite3_prepare_v2(store, "SELECT path,version,device,inode,uid,alias,production,writable,online"
        " FROM roots r WHERE version=(SELECT max(version) FROM roots WHERE path=r.path)", -1, &s, NULL)) return nil;
    NSDictionary *result = @{@"version":@0, @"online":@YES, @"writable":@YES, @"uid":@(geteuid())};
    BOOL contains = NO;
    int rc;
    while ((rc = sqlite3_step(s)) == SQLITE_ROW) {
        NSString *root = [NSString stringWithUTF8String:(const char *)sqlite3_column_text(s, 0)];
        NSArray *key = @[@(sqlite3_column_int64(s, 2)), @(sqlite3_column_int64(s, 3))];
        if (!root.length) break;
        if (!within(path, root) && ![parents containsObject:key]) {
            if (within(root, path) || [path isEqual:@"/"]) contains = YES;
            continue;
        }
        struct stat st;
        if (result[@"root"] || !within(path, root) || ![parents containsObject:key] ||
            lstat(root.fileSystemRepresentation, &st) || !S_ISDIR(st.st_mode) ||
            st.st_dev != sqlite3_column_int64(s, 2) || st.st_ino != (ino_t)sqlite3_column_int64(s, 3) ||
            sqlite3_column_int64(s, 4) != geteuid()) break;
        NSString *alias = [NSString stringWithUTF8String:(const char *)sqlite3_column_text(s, 5)];
        if (!alias.length) break;
        result = @{@"root":root, @"version":@(sqlite3_column_int64(s, 1)), @"uid":@(geteuid()),
                   @"alias":alias, @"production":@(sqlite3_column_int(s, 6)),
                   @"writable":@(sqlite3_column_int(s, 7)), @"online":@(sqlite3_column_int(s, 8))};
    }
    sqlite3_finalize(s);
    if (rc != SQLITE_DONE) return nil;
    return contains ? @{@"version":@0, @"online":@YES, @"writable":@YES,
                        @"uid":@(geteuid()), @"contains":@YES} : result;
}

BOOL consent(NSDictionary *profile, NSDictionary *request) {
    return ![profile[@"production"] boolValue] ||
        ([profile[@"alias"] isEqual:request[@"alias"]] && [@"1" isEqual:request[@"count"]]);
}

static BOOL flag(id value) {
    return [value isKindOfClass:NSNumber.class] && CFGetTypeID((__bridge CFTypeRef)value) == CFBooleanGetTypeID();
}

// A disconnected profile still owns its alias until it is renamed.
static BOOL alias_available(NSString *path, NSString *alias) {
    sqlite3_stmt *s = NULL;
    if (sqlite3_prepare_v2(store, "SELECT alias FROM roots r WHERE path<>? AND version="
        "(SELECT max(version) FROM roots WHERE path=r.path)", -1, &s, NULL)) return NO;
    NSString *key = fold_name(alias);
    int rc = sqlite3_bind_text(s, 1, path.UTF8String, -1, SQLITE_TRANSIENT);
    if (rc == SQLITE_OK) {
        while ((rc = sqlite3_step(s)) == SQLITE_ROW) {
            NSString *other = [NSString stringWithUTF8String:(const char *)sqlite3_column_text(s,0)];
            if (!other || [key isEqual:fold_name(other)]) break;
        }
    }
    sqlite3_finalize(s);
    return rc == SQLITE_DONE;
}

static BOOL configure(int fd, NSDictionary *p, NSDictionary *r) {
    NSString *path = physical(fd), *alias = r[@"alias"];
    struct stat st;
    if (!path || [path isEqual:@"/"] || p[@"contains"] || (p[@"root"] && ![path isEqual:p[@"root"]]) ||
        ![alias isKindOfClass:NSString.class] || !alias.length || alias.length > 32 ||
        [alias rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location != NSNotFound ||
        ![alias isEqual:[alias stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet]] ||
        !flag(r[@"production"]) || !flag(r[@"writable"]) || !flag(r[@"online"]) ||
        ![r[@"kind"] isEqual:@"local"] || fstat(fd, &st)) return NO;
    if ([r[@"writable"] boolValue] && (!p[@"root"] ||
        ([r[@"production"] boolValue] && ![p[@"production"] boolValue]))) return NO;
    BOOL ok = execute("BEGIN IMMEDIATE") && alias_available(path,alias) && sql(store,
        "INSERT INTO roots(path,version,device,inode,uid,alias,production,writable,online)"
        " VALUES(%Q,%lld,%lld,%lld,%lld,%Q,%d,%d,%d)",path.UTF8String,[p[@"version"] longLongValue]+1,
        (Number)st.st_dev,(Number)st.st_ino,(Number)geteuid(),alias.UTF8String,
        [r[@"production"] intValue],[r[@"writable"] intValue],[r[@"online"] intValue]) &&
        execute("UPDATE transfers SET state='waiting',reason='approval',version=version+1"
                " WHERE state IN('queued','active') AND id IN (SELECT id FROM blocked_access);COMMIT");
    if (!ok) execute("ROLLBACK");
    return ok;
}

static NSDictionary *summary(NSDictionary *p, NSNumber *before) {
    if (!p[@"root"]) return p;
    NSMutableDictionary *result = [p mutableCopy];
    sqlite3_stmt *s = NULL;
    if (sqlite3_prepare_v2(store, "SELECT observed,report FROM probes WHERE path=? AND version=? ORDER BY id DESC LIMIT 1",
                           -1, &s, NULL)) return nil;
    sqlite3_bind_text(s, 1, [p[@"root"] UTF8String], -1, SQLITE_TRANSIENT);
    sqlite3_bind_int64(s, 2, [p[@"version"] longLongValue]);
    if (sqlite3_step(s) == SQLITE_ROW) {
        result[@"time"] = @(sqlite3_column_int64(s, 0));
        result[@"report"] = [NSString stringWithUTF8String:(const char *)sqlite3_column_text(s, 1)];
    }
    sqlite3_finalize(s);
    if (sqlite3_prepare_v2(store, "SELECT id,residue FROM probes WHERE path=? AND residue IS NOT NULL AND id<? ORDER BY id DESC LIMIT 2",
                           -1, &s, NULL)) return nil;
    sqlite3_bind_text(s, 1, [p[@"root"] UTF8String], -1, SQLITE_TRANSIENT);
    sqlite3_bind_int64(s, 2, before ? before.longLongValue : INT64_MAX);
    if (sqlite3_step(s) == SQLITE_ROW) {
        NSNumber *cursor = @(sqlite3_column_int64(s,0));
        result[@"residue"] = [NSString stringWithUTF8String:(const char *)sqlite3_column_text(s, 1)];
        if (sqlite3_step(s) == SQLITE_ROW) result[@"before"] = cursor;
    }
    sqlite3_finalize(s);
    return result;
}

static BOOL readable(int fd, NSString *name) {
    if (![name isKindOfClass:NSString.class] || !name.length || [name containsString:@"/"] ||
        [name rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location != NSNotFound) return NO;
    struct stat st;
    if (fstatat(fd, name.fileSystemRepresentation, &st, AT_SYMLINK_NOFOLLOW) || !S_ISREG(st.st_mode)) return NO;
    int sample = openat(fd, name.fileSystemRepresentation, O_RDONLY | O_NOFOLLOW | O_NONBLOCK);
    if (sample < 0) return NO;
    char c;
    BOOL ok = !fstat(sample, &st) && S_ISREG(st.st_mode) && read(sample, &c, 1) >= 0;
    close(sample);
    return ok;
}

static NSString *outcome(BOOL attempted, BOOL ok) {
    return attempted ? (ok ? @"berhasil" : @"gagal") : @"belum diuji";
}

static NSString *trialToken;
static NSDictionary *trial(int fd, NSDictionary *p, NSDictionary *r, NSString *readStatus) {
    static NSDictionary *snapshot;
    static double until;
    NSString *previous = trialToken;
    trialToken = nil;
    struct stat st;
    if (![p[@"writable"] boolValue] || faccessat(fd, ".", W_OK | X_OK, 0) || fstat(fd, &st)) return nil;
    NSDictionary *facts = @{@"profile":p, @"mode":@(st.st_mode), @"owner":@(st.st_uid), @"group":@(st.st_gid),
                            @"change":@(st.st_ctimespec.tv_sec), @"ns":@(st.st_ctimespec.tv_nsec)};
    if ([r[@"op"] isEqual:@"trial"]) {
        snapshot = facts;
        trialToken = NSUUID.UUID.UUIDString;
        until = NSProcessInfo.processInfo.systemUptime + 300;
        return @{@"token":trialToken, @"profile":p, @"items":@1};
    }
    if (![previous isEqual:r[@"token"]] || ![snapshot isEqual:facts] ||
        NSProcessInfo.processInfo.systemUptime >= until || !flag(r[@"approved"]) ||
        ![r[@"approved"] boolValue] || !consent(p,r)) return nil;

    // Keep a durable name even if the worker stops between create and cleanup.
    NSString *name = [@".btfs-test-" stringByAppendingString:NSUUID.UUID.UUIDString];
    const char *leaf = name.fileSystemRepresentation;
    if (!sql(store,"INSERT INTO probes(path,version,report,residue) VALUES(%Q,%lld,'Uji terputus',%Q)",
             [p[@"root"] UTF8String],[p[@"version"] longLongValue],name.UTF8String)) return nil;
    Number row = sqlite3_last_insert_rowid(store);
    int item = openat(fd, leaf, O_RDWR | O_CREAT | O_EXCL | O_NOFOLLOW, 0600);
    BOOL wrote = item >= 0 && write(item, "A", 1) == 1 && !fsync(item);
    BOOL resumed = wrote && pwrite(item, "B", 1, 1) == 1 && !fsync(item);
    char data[3];
    BOOL verified = resumed && pread(item, data, sizeof data, 0) == 2 && !memcmp(data,"AB",2);
    test_stop("probe");
    struct stat openItem, found;
    BOOL removed = item >= 0 && [p isEqual:policy(fd)] &&
        !fstat(item, &openItem) && !fstatat(fd,leaf,&found,AT_SYMLINK_NOFOLLOW) &&
        found.st_dev == openItem.st_dev && found.st_ino == openItem.st_ino && found.st_nlink == 1 &&
        !unlinkat(fd,leaf,0);
    if (item >= 0) close(item);
    NSString *status = [readStatus stringByAppendingFormat:@"Tulis %@ · Lanjut %@ · Verifikasi %@ · Pembersihan %@",
        outcome(YES,wrote),outcome(wrote,resumed),outcome(resumed,verified),outcome(item>=0,removed)];
    if (!sql(store,"UPDATE probes SET report=%Q,residue=%Q WHERE id=%lld",
        status.UTF8String,item<0 || removed ? NULL : leaf,row)) return nil;
    return summary(p,nil);
}

static NSDictionary *handle(int fd, NSDictionary *r) {
    NSDictionary *p = policy(fd);
    NSString *op = r[@"op"];
    if (!p) return nil;
    if ([op isEqual:@"connection"]) {
        if (r[@"before"] && ![r[@"before"] isKindOfClass:NSNumber.class]) return nil;
        return summary(p,r[@"before"]);
    }
    if (flag(r[@"version"]) || flag(r[@"uid"]) || ![p[@"version"] isEqual:r[@"version"]] || ![p[@"uid"] isEqual:r[@"uid"]]) return nil;
    if ([op isEqual:@"configure"]) return configure(fd,p,r) ? summary(policy(fd),nil) : nil;
    NSString *location = physical(fd);
    BOOL probe = [op isEqual:@"probe"];
    if (!location || ![p[@"online"] boolValue] ||
        ![p[@"root"] isEqual:probe ? (r[@"root"] ?: location) : location]) return nil;

    NSString *status = [NSString stringWithFormat:@"Terjangkau · Autentikasi berhasil · Daftar %@ · Baca %@ · ",
        entries(fd) ? @"berhasil" : @"gagal", ![r[@"name"] isKindOfClass:NSString.class] || ![r[@"name"] length]
        ? @"belum diuji" : readable(fd,r[@"name"]) ? @"berhasil" : @"gagal"];
    if (!probe) return trial(fd,p,r,status);
    status = [NSString stringWithFormat:@"Folder uji %@\n%@",location,status];
    status = [status stringByAppendingString:@"Tulis, lanjut, verifikasi dan pembersihan belum diuji"];
    if (!sql(store,"INSERT INTO probes(path,version,report) VALUES(%Q,%lld,%Q)",
             [p[@"root"] UTF8String],[p[@"version"] longLongValue],status.UTF8String)) return nil;
    return summary(p,nil);
}

NSDictionary *connection_request(NSDictionary *request) {
    NSString *path = request[@"path"];
    int fd = [path isKindOfClass:NSString.class] &&
        [path rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location == NSNotFound ? directory_fd(path) : -1;
    NSDictionary *result = fd >= 0 ? handle(fd, request) : nil;
    if ([request[@"op"] isEqual:@"writeTest"]) trialToken = nil;
    if (fd >= 0) close(fd);
    return result ?: @{@"error":@"Periksa alias unik, lokasi, akun, versi dan izin koneksi."};
}
