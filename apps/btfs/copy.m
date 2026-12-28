#import "panels.h"
#include <CommonCrypto/CommonDigest.h>
#include <fcntl.h>
#include <dirent.h>
#include <sys/mount.h>
#include <sys/stat.h>
#include <unistd.h>

// Only the worker loop owns this state. A turn processes at most one block.
static NSDictionary *preview, *running;
static NSString *ticket, *partName;
static double expiry;
static int input = -1, output = -1, folder = -1;
static CC_SHA256_CTX hash;
static NSString *expected;
static Number offset;

BOOL sql(sqlite3 *db, const char *format, ...) {
    va_list args;
    va_start(args, format);
    char *statement = sqlite3_vmprintf(format, args);
    va_end(args);
    BOOL ok = statement && sqlite3_exec(db, statement, NULL, NULL, NULL) == SQLITE_OK;
    sqlite3_free(statement);
    return ok;
}

static NSString *encode(id value) {
    NSData *data = [NSJSONSerialization dataWithJSONObject:value options:0 error:nil];
    return [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
}

static id decode(const char *text, size_t count) {
    if (!text) return nil;
    return [NSJSONSerialization JSONObjectWithData:[NSData dataWithBytes:text length:count]
        options:NSJSONReadingMutableContainers error:nil];
}

static id column(sqlite3_stmt *row, int i) {
    return decode((const char *)sqlite3_column_text(row, i), sqlite3_column_bytes(row, i));
}

static BOOL clean(id text) {
    return [text isKindOfClass:NSString.class] && [text length] &&
        [text rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location == NSNotFound;
}

NSDictionary *current_tab(NSDictionary *layout, NSInteger side) {
    NSDictionary *panel = layout[@"panels"][side];
    return panel[@"tabs"][[panel[@"index"] unsignedIntegerValue]];
}

static BOOL index_ok(id index, id list) {
    return [index isKindOfClass:NSNumber.class] && [list isKindOfClass:NSArray.class] &&
        [index unsignedIntegerValue] < [list count] && [index isEqual:@([index unsignedIntegerValue])];
}

static BOOL paths(id list) {
    if (![list isKindOfClass:NSArray.class]) return NO;
    for (id path in list) if (!clean(path) || ![path hasPrefix:@"/"]) return NO;
    return YES;
}

static BOOL valid(id state) {
    if (![state isKindOfClass:NSDictionary.class] || !index_ok(state[@"active"], state[@"panels"]) ||
        [state[@"panels"] count] != 2 || !paths(state[@"marks"]) ||
        ![state[@"pairs"] isKindOfClass:NSArray.class]) return NO;
    for (id pair in state[@"pairs"]) {
        if (![pair isKindOfClass:NSDictionary.class] || !paths(pair[@"dirs"]) ||
            [pair[@"dirs"] count] != 2 || !index_ok(pair[@"active"], pair[@"dirs"])) return NO;
    }
    for (id panel in state[@"panels"]) {
        if (![panel isKindOfClass:NSDictionary.class] || !index_ok(panel[@"index"], panel[@"tabs"])) return NO;
        for (id tab in panel[@"tabs"]) {
            if (![tab isKindOfClass:NSDictionary.class] || !paths(tab[@"history"]) ||
                !index_ok(tab[@"at"], tab[@"history"]) ||
                ![tab[@"dir"] isEqual:tab[@"history"][[tab[@"at"] unsignedIntegerValue]]] ||
                ![tab[@"choice"] isKindOfClass:NSString.class] ||
                ![tab[@"filter"] isKindOfClass:NSString.class] ||
                ![tab[@"reverse"] isKindOfClass:NSNumber.class] ||
                ![tab[@"scroll"] isKindOfClass:NSNumber.class]) return NO;
        }
    }
    return YES;
}

int directory_fd(NSString *path) {
    if (![path hasPrefix:@"/"] || [path containsString:@"//"]) return -1;
    int fd = open("/", O_RDONLY | O_DIRECTORY | O_CLOEXEC);
    for (NSString *component in path.pathComponents) {
        if ([component isEqual:@"/"]) continue;
        if ([component isEqual:@"."] || [component isEqual:@".."]) { close(fd); return -1; }
        int child = openat(fd, component.fileSystemRepresentation, O_SEARCH | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
        close(fd);
        if (child < 0) return -1;
        fd = child;
    }
    struct statfs fs;
    if (fstatfs(fd, &fs) || !(fs.f_flags & MNT_LOCAL)) { close(fd); return -1; }
    return fd;
}

static NSArray *identity(struct stat st) {
    return @[@(st.st_dev), @(st.st_ino), @(st.st_mode), @(st.st_uid), @(st.st_gid)];
}

static NSArray *revision(struct stat st) {
    return @[identity(st), @(st.st_size), @(st.st_mtimespec.tv_sec), @(st.st_mtimespec.tv_nsec),
             @(st.st_ctimespec.tv_sec), @(st.st_ctimespec.tv_nsec)];
}

// Enumerate the pinned directory, including on case sensitive volumes.
// Two equivalent entries are ambiguous. Never choose between them.
NSDictionary *entries(int fd) {
    int scan = openat(fd, ".", O_RDONLY | O_DIRECTORY);
    if (scan < 0) return nil;
    DIR *stream = fdopendir(scan);
    if (!stream) { close(scan); return nil; }
    NSMutableDictionary *names = [NSMutableDictionary new];
    for (;;) {
        errno = 0;
        struct dirent *item = readdir(stream);
        if (!item) {
            BOOL ok = !errno;
            closedir(stream);
            return ok ? names : nil;
        }
        NSString *name = [NSString stringWithUTF8String:item->d_name];
        if (!name) { closedir(stream); return nil; }
        NSString *key = fold_name(name);
        names[key] = names[key] ? NSNull.null : name;
    }
}

static BOOL vacant(int fd, NSString *name) {
    NSDictionary *items = entries(fd);
    return items && !items[fold_name(name)];
}

static NSDictionary *inspect(NSDictionary *layout, Number version, int src, int dst,
                             int *file, NSString **problem, Number *freeBytes) {
    int side = [layout[@"active"] intValue];
    NSDictionary *tab = current_tab(layout, side);
    NSString *name = tab[@"choice"], *dest = current_tab(layout, 1-side)[@"dir"];
    *problem = @"Pilih satu file biasa dan dua folder lokal yang dapat diakses.";
    if (src < 0 || dst < 0 || !clean(name) || [name containsString:@"/"] ||
        [name isEqual:@"."] || [name isEqual:@".."]) return nil;
    struct stat from, to, item, other;
    if (fstat(src, &from) || fstat(dst, &to) ||
        fstatat(src, name.fileSystemRepresentation, &item, AT_SYMLINK_NOFOLLOW) || !S_ISREG(item.st_mode)) return nil;
    *problem = @"Izin baca sumber atau tulis tujuan tidak tersedia.";
    NSDictionary *sourcePolicy = policy(src), *targetPolicy = policy(dst);
    if (![sourcePolicy[@"online"] boolValue] || ![targetPolicy[@"online"] boolValue] ||
        ![targetPolicy[@"writable"] boolValue]) return nil;
    *file = openat(src, name.fileSystemRepresentation, O_RDONLY | O_NOFOLLOW | O_NONBLOCK);
    if (*file < 0 || fstat(*file, &item) || !S_ISREG(item.st_mode) || faccessat(dst, ".", W_OK | X_OK, 0)) return nil;
    *problem = @"Daftar tujuan belum lengkap.";
    NSDictionary *names = entries(dst);
    if (!names) return nil;
    long limit = fpathconf(dst, _PC_NAME_MAX);
    NSString *result = name;
    NSMutableArray *conflicts = [NSMutableArray new];
    for (int n = 2; ; n++) {
        *problem = @"Nama tujuan tidak aman atau tidak tersedia.";
        if (n > 102 || !result.length) return nil;
        if (limit <= 0 || strlen(result.fileSystemRepresentation) > (size_t)MIN(limit, 255L)) {
            *problem = @"Nama hasil terlalu panjang atau batas volume belum diketahui.";
            return nil;
        }
        NSString *existing = names[fold_name(result)];
        if (!existing) break;
        if (![existing isKindOfClass:NSString.class] ||
            fstatat(dst, existing.fileSystemRepresentation, &other, AT_SYMLINK_NOFOLLOW)) return nil;
        *problem = @"Tujuan sama dengan sumber atau berupa tautan.";
        if (S_ISLNK(other.st_mode) || (other.st_dev == item.st_dev && other.st_ino == item.st_ino)) return nil;
        [conflicts addObject:@[existing, revision(other)]];
        result = [name.stringByDeletingPathExtension stringByAppendingFormat:@" (%d)", n];
        if (name.pathExtension.length) result = [result stringByAppendingPathExtension:name.pathExtension];
    }
    *problem = @"Nama atau file sedang dipesan, atau bukti reservasi tidak tersedia. Tinjau ulang.";
    NSDictionary *needed = copy_claims([tab[@"dir"] stringByAppendingPathComponent:name], &item,
                                      nil, NULL, [dest stringByAppendingPathComponent:result]);
    if (!claims_available(needed, NULL, nil)) return nil;
    struct statfs fs;
    *problem = @"Ruang bebas belum diketahui.";
    if (fstatfs(dst, &fs)) return nil;
    *freeBytes = (Number)fs.f_bavail * fs.f_bsize;
    if (testing && getenv("BTFS_TEST_SPACE")) *freeBytes = MIN(*freeBytes, atoll(getenv("BTFS_TEST_SPACE")));
    *problem = *freeBytes < item.st_size ? @"Ruang tujuan kurang." : nil;
    return @{@"from":tab[@"dir"], @"to":dest, @"name":name, @"result":result, @"size":@(item.st_size),
             @"side":@(side), @"version":@(version), @"source":revision(item), @"conflicts":conflicts,
             @"sourceChange":@[@(from.st_ctimespec.tv_sec),@(from.st_ctimespec.tv_nsec)],
             @"targetChange":@[@(to.st_ctimespec.tv_sec),@(to.st_ctimespec.tv_nsec)],
             @"sourcePolicy":sourcePolicy, @"targetPolicy":targetPolicy,
             @"leftID":identity(from), @"rightID":identity(to), @"uid":@(geteuid())};
}

static NSDictionary *claims(void) {
    struct stat a, b;
    if (fstat(input, &a) || fstat(output, &b)) return nil;
    NSString *dir = running[@"to"];
    return copy_claims([running[@"from"] stringByAppendingPathComponent:running[@"name"]], &a,
                       [dir stringByAppendingPathComponent:partName], &b,
                       [dir stringByAppendingPathComponent:running[@"result"]]);
}

static NSDictionary *held;
// Check the source and destination under the registry lock before creating
// a partial. Keep that lock until its own identity has been claimed too.
static BOOL reserve(sqlite3 *db) {
    struct stat st;
    if (!db || fstat(input, &st)) return NO;
    NSString *dir = running[@"to"];
    NSDictionary *required = copy_claims([running[@"from"] stringByAppendingPathComponent:running[@"name"]],
        &st, nil, NULL, [dir stringByAppendingPathComponent:running[@"result"]]);
    if (!required || !vacant(folder, running[@"result"]) || !claims_available(required, db, nil)) return NO;
    for (int step = 0; step < 2; step++) {
        if (step) {
            output = openat(folder, partName.fileSystemRepresentation, O_RDWR | O_CREAT | O_EXCL | O_NOFOLLOW, 0600);
            if (output < 0 || !(held = claims())) return NO;
        }
        NSDictionary *keys = step ? held : required;
        for (NSString *key in keys) {
            if (step && required[key]) {
                if (![required[key] isEqual:held[key]]) return NO;
                continue;
            }
            int mode = [keys[key] intValue];
            if (!sql(db, "INSERT INTO marker SELECT %Q,%Q,1,%d,1 WHERE NOT EXISTS("
                     "SELECT 1 FROM marker WHERE resource=%Q AND (%d OR access!=0 OR format!=1 OR generation<=0 OR length(owner)!=36))",
                     key.UTF8String, ticket.UTF8String, mode, key.UTF8String, mode) || sqlite3_changes(db) != 1) return NO;
        }
    }
    for (NSString *key in required) if (!held[key]) return NO;
    return sql(store, "UPDATE local_copies SET claims=%Q WHERE token=%Q",
               encode(held).UTF8String, ticket.UTF8String) && sql(db, "COMMIT");
}

static BOOL matches(sqlite3 *db) {
    sqlite3_stmt *s = NULL;
    if (!db || sqlite3_prepare_v2(db, "SELECT resource,access,generation,format FROM marker WHERE owner=?",
            -1, &s, NULL)) return NO;
    sqlite3_bind_text(s, 1, ticket.UTF8String, -1, SQLITE_TRANSIENT);
    NSMutableDictionary *found = [NSMutableDictionary new];
    int rc;
    while ((rc = sqlite3_step(s)) == SQLITE_ROW) {
        NSString *key = [NSString stringWithUTF8String:(const char *)sqlite3_column_text(s, 0)];
        if (!key || sqlite3_column_int64(s, 2) != 1 || sqlite3_column_int64(s, 3) != 1) break;
        found[key] = @(sqlite3_column_int(s, 1));
    }
    sqlite3_finalize(s);
    return rc == SQLITE_DONE && [held isEqual:found];
}

static BOOL reserved;
static void finish(NSString *message, BOOL verified) {
    if (input >= 0) close(input);
    if (output >= 0) close(output);
    if (folder >= 0) close(folder);
    input = output = folder = -1;
    BOOL saved = sql(store, "UPDATE local_copies SET result=%Q,digest=%Q WHERE token=%Q",
                     message.UTF8String, verified ? expected.UTF8String : NULL, ticket.UTF8String);
    if (reserved && saved && verified) {
        sqlite3 *db = copy_registry(false);
        BOOL released = matches(db) &&
            sql(db, "DELETE FROM marker WHERE owner=%Q AND generation=1 AND format=1;COMMIT", ticket.UTF8String);
        sqlite3_close(db);
        if (released) sql(store, "UPDATE local_copies SET claims=NULL WHERE token=%Q", ticket.UTF8String);
        else sql(store, "UPDATE local_copies SET result='Terverifikasi, periksa reservasi' WHERE token=%Q", ticket.UTF8String);
    }
    running = held = nil;
    expected = partName = ticket = nil;
    reserved = NO;
}

static BOOL authorized(void) {
    int src = directory_fd(running[@"from"]), dst = directory_fd(running[@"to"]);
    struct stat a,b;
    BOOL ok = src >= 0 && dst >= 0 && !fstat(src,&a) && !fstat(dst,&b) &&
        [identity(a) isEqual:running[@"leftID"]] && [identity(b) isEqual:running[@"rightID"]] &&
        !faccessat(src,[running[@"name"] fileSystemRepresentation],R_OK,0) &&
        !faccessat(dst,".",W_OK | X_OK,0) &&
        [running[@"sourcePolicy"] isEqual:policy(src)] && [running[@"targetPolicy"] isEqual:policy(dst)];
    if (src >= 0) close(src);
    if (dst >= 0) close(dst);
    return ok;
}

static BOOL stable(void) {
    int src = directory_fd(running[@"from"]), dst = directory_fd(running[@"to"]);
    struct stat a, b, file, part, opened;
    NSString *name = running[@"name"];
    BOOL ok = src >= 0 && dst >= 0 && !fstat(src, &a) && !fstat(dst, &b) &&
        [identity(a) isEqual:running[@"leftID"]] && [identity(b) isEqual:running[@"rightID"]] &&
        !fstatat(src, name.fileSystemRepresentation, &file, AT_SYMLINK_NOFOLLOW) &&
        [revision(file) isEqual:running[@"source"]] && !fstat(output, &opened) &&
        !fstatat(dst, partName.fileSystemRepresentation, &part, AT_SYMLINK_NOFOLLOW) &&
        part.st_nlink == 1 && [revision(opened) isEqual:revision(part)] &&
        part.st_size == [running[@"size"] longLongValue] && [held isEqual:claims()];
    if (src >= 0) close(src);
    if (dst >= 0) close(dst);
    return ok;
}

static NSString *digest(void) {
    unsigned char value[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256_Final(value, &hash);
    NSMutableString *hex = [NSMutableString new];
    for (size_t i = 0; i < sizeof value; i++) [hex appendFormat:@"%02x", value[i]];
    return hex;
}

bool copy_busy(void) { return running != nil; }

void copy_step(void) {
    @autoreleasepool {
        if (!authorized()) {
            finish(@"Menunggu akun dan izin yang sama. Periksa bagian sebelum meninjau ulang.", NO);
            return;
        }
        static unsigned char block[1 << 20];
        static NSArray *written;
        Number left = [running[@"size"] longLongValue] - offset;
        if (left) {
            ssize_t n = pread(expected ? output : input, block, MIN(left, (Number)sizeof block), offset);
            if (n <= 0 || (!expected && pwrite(output, block, n, offset) != n)) {
                finish(@"Periksa bagian yang belum lengkap", NO);
                return;
            }
            CC_SHA256_Update(&hash, block, (CC_LONG)n);
            offset += n;
            return;
        }
        struct stat st;
        if (!expected) {
            if (fsync(output) || fstat(output, &st) || !stable()) {
                finish(@"Perubahan terdeteksi, periksa bagian", NO);
                return;
            }
            written = revision(st);
            expected = digest();
            CC_SHA256_Init(&hash);
            offset = 0;
            test_stop("readback");
            return;
        }
        sqlite3 *db = copy_registry(false);
        NSString *name = running[@"result"];
        BOOL ok = [expected isEqual:digest()] && matches(db) && claims_available(held, db, ticket) && vacant(folder, name) && stable() &&
            !fstat(output, &st) && [written isEqual:revision(st)] &&
            !renameatx_np(folder, partName.fileSystemRepresentation, folder, name.fileSystemRepresentation, RENAME_EXCL);
        struct stat final;
        ok = ok && !fstatat(folder, name.fileSystemRepresentation, &final, AT_SYMLINK_NOFOLLOW) &&
            final.st_dev == st.st_dev && final.st_ino == st.st_ino && final.st_size == st.st_size && final.st_nlink == 1;
        sqlite3_close(db);
        finish(ok ? @"Terverifikasi" : @"Periksa hasil dan reservasi", ok);
    }
}

static NSDictionary *workspace(void) {
    sqlite3_stmt *s = NULL;
    if (sqlite3_prepare_v2(store, "SELECT layout FROM workspace", -1, &s, NULL)) return nil;
    NSDictionary *state = sqlite3_step(s) == SQLITE_ROW ? column(s, 0) : nil;
    sqlite3_finalize(s);
    return valid(state) ? state : nil;
}

static NSDictionary *handle(NSDictionary *request) {
    NSDictionary *invalid = @{@"error":@"Tinjau ulang. Pilihan, hak atau file berubah."};
    if (![request isKindOfClass:NSDictionary.class]) return invalid;
    id op = request[@"op"];
    if ([@[@"scan", @"page", @"cancel", @"digest", @"prepareFile", @"applyFile"] containsObject:op ?: @""]) return inventory_request(request);
    if ([@[@"connection", @"configure", @"probe", @"trial", @"writeTest"] containsObject:op ?: @""])
        return connection_request(request);
    Number v = scalar("SELECT coalesce(max(version),0) FROM workspace");
    if (v < 0) return invalid;
    if ([op isEqual:@"load"]) {
        if (!v) return @{@"v":@0};
        NSDictionary *layout = workspace();
        return layout ? @{@"v":@(v), @"state":layout} : invalid;
    }
    if ([op isEqual:@"drawer"]) {
        sqlite3_stmt *row = NULL;
        if (sqlite3_prepare_v2(store, "SELECT plan,result FROM local_copies ORDER BY rowid DESC LIMIT 30", -1, &row, NULL))
            return invalid;
        NSMutableArray *lines = [NSMutableArray new];
        while (sqlite3_step(row) == SQLITE_ROW) {
            NSDictionary *p = column(row, 0);
            if (![p isKindOfClass:NSDictionary.class]) break;
            NSString *line = [NSString stringWithFormat:@"%s · %@ (%@ byte) → %@/%@",
                sqlite3_column_text(row, 1), p[@"name"], p[@"size"], p[@"to"], p[@"result"]];
            if (encode([lines arrayByAddingObject:line]).length > 14000) break;
            [lines addObject:line];
        }
        sqlite3_finalize(row);
        return @{@"lines":lines};
    }
    if (![@(v) isEqual:request[@"v"]]) {
        if ([op isEqual:@"confirm"]) preview = nil;
        return invalid;
    }
    if ([op isEqual:@"save"]) {
        NSDictionary *layout = request[@"state"];
        if (!valid(layout)) return invalid;
        NSString *text = encode(layout);
        if ([text lengthOfBytesUsingEncoding:NSUTF8StringEncoding] > 60000 ||
            !sql(store, "INSERT OR REPLACE INTO workspace VALUES(1,%lld,%Q)", v+1, text.UTF8String)) return invalid;
        preview = nil;
        return @{@"v":@(v+1)};
    }
    BOOL confirm = [op isEqual:@"confirm"];
    if (running) return @{@"error":@"Tunggu salinan aktif selesai."};
    if (confirm && (!preview || ![ticket isEqual:request[@"token"]] ||
        NSProcessInfo.processInfo.systemUptime >= expiry || !consent(preview[@"targetPolicy"],request))) {
        preview = nil;
        return invalid;
    }
    if (!confirm && ![op isEqual:@"preview"]) return invalid;
    NSDictionary *previous = preview;
    preview = nil;
    NSDictionary *state = workspace();
    if (!state) return invalid;
    int side = [state[@"active"] intValue];
    int src = directory_fd(current_tab(state, side)[@"dir"]);
    int dst = directory_fd(current_tab(state, 1-side)[@"dir"]);
    int file = -1;
    NSString *problem = nil;
    Number freeBytes = 0;
    NSDictionary *plan = inspect(state, v, src, dst, &file, &problem, &freeBytes);
    if (src >= 0) close(src);
    if (!confirm || problem || !plan || ![previous isEqual:plan]) {
        if (file >= 0) close(file);
        if (dst >= 0) close(dst);
        if (confirm) return invalid;
        if (!plan) return @{@"error":problem};
        if (problem) return @{@"plan":plan, @"free":@(freeBytes), @"error":problem};
        preview = plan;
        ticket = NSUUID.UUID.UUIDString;
        expiry = NSProcessInfo.processInfo.systemUptime + 300;
        return @{@"token":ticket, @"plan":plan, @"free":@(freeBytes)};
    }
    if (!sql(store, "INSERT INTO local_copies(token,plan,result) VALUES(%Q,%Q,'Menyalin')",
             ticket.UTF8String, encode(plan).UTF8String)) {
        close(file);
        close(dst);
        return invalid;
    }
    running = plan;
    input = file;
    folder = dst;
    partName = [NSString stringWithFormat:@".btfs-%@.part", ticket];
    sqlite3 *db = copy_registry(true);
    reserved = authorized() && reserve(db);
    sqlite3_close(db);
    if (!reserved) {
        finish(@"Ditahan. Periksa reservasi dan bagian.", NO);
        return @{@"error":@"Tidak dapat memesan file. Tinjau ulang."};
    }
    offset = 0;
    CC_SHA256_Init(&hash);
    test_stop("copy");
    return @{@"accepted":@YES};
}

char *panel_request(const char *bytes, size_t size) {
    @autoreleasepool {
        return strdup(encode(handle(decode(bytes, size))).UTF8String);
    }
}
