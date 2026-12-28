#import "panels.h"
#include <CommonCrypto/CommonDigest.h>
#include <dirent.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>

// One private cursor per worker. A new search invalidates the earlier ticket.
@interface Inventory : NSObject {
    DIR *stream;
    NSString *folder;
    NSMutableArray *pending, *order;
    NSUInteger checked;
    NSMutableDictionary *names;
    NSInteger page;
    NSString *problem;
    BOOL finished;
}
@property NSString *root, *key;
@property NSDictionary *profile, *plan;
@property NSArray *ancestors;
@property NSMutableDictionary *records;
@property BOOL recursive;
@property double deadline;
@end

static BOOL component(id name) {
    return [name isKindOfClass:NSString.class] && [name length] &&
        ![name isEqual:@"."] && ![name isEqual:@".."] && ![name containsString:@"/"] &&
        [name rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location == NSNotFound &&
        strlen([name fileSystemRepresentation]) <= NAME_MAX;
}

static NSDictionary *record(struct stat s) {
    NSString *kind = S_ISREG(s.st_mode) ? @"File" : S_ISDIR(s.st_mode) ? @"Folder" :
        S_ISLNK(s.st_mode) ? @"Symlink" : @"Khusus";
    return @{@"kind":kind, @"size":@(S_ISREG(s.st_mode) ? s.st_size : 0),
        @"time":@(s.st_mtimespec.tv_sec), @"mode":@(s.st_mode), @"uid":@(s.st_uid),
        @"device":@(s.st_dev), @"inode":@(s.st_ino), @"gid":@(s.st_gid),
        @"mt":@(s.st_mtimespec.tv_nsec), @"ct":@(s.st_ctimespec.tv_sec), @"ns":@(s.st_ctimespec.tv_nsec)};
}

@implementation Inventory
- (void)dealloc { if (stream) closedir(stream); }

- (int)openFolder:(NSString *)relative {
    NSString *path = relative.length ? [_root stringByAppendingPathComponent:relative] : _root;
    int fd = directory_fd(path);
    struct stat st;
    if (fd >= 0 && !fstat(fd,&st) && [policy(fd) isEqual:_profile] &&
        [_records[relative] isEqual:record(st)]) return fd;
    if (fd >= 0) close(fd);
    return -1;
}

- (NSArray *)ancestry:(NSString *)path {
    NSString *boundary = _profile[@"root"];
    if (!boundary) return nil;
    NSMutableArray *nodes = [NSMutableArray new];
    for (;;) {
        int fd = directory_fd(path);
        if (fd < 0) return nil;
        struct stat st;
        BOOL valid = !fstat(fd,&st) && st.st_uid == geteuid() && !(st.st_mode & 0022) &&
            [policy(fd) isEqual:_profile];
        close(fd);
        if (!valid) return nil;
        [nodes addObject:record(st)];
        if ([path isEqual:boundary]) return nodes;
        if (![path hasPrefix:[boundary stringByAppendingString:@"/"]]) return nil;
        path = path.stringByDeletingLastPathComponent;
    }
}

- (BOOL)controlled:(NSString *)relative {
    for (NSString *part = relative; part.length; part = part.stringByDeletingLastPathComponent) {
        int fd = [self openFolder:part];
        if (fd < 0) return NO;
        close(fd);
        NSDictionary *node = _records[part];
        if ([node[@"uid"] unsignedIntValue] != geteuid() || ([node[@"mode"] intValue] & 0022)) return NO;
    }
    return [_ancestors isEqual:[self ancestry:_root]];
}

- (BOOL)start:(NSDictionary *)r {
    _root = r[@"path"];
    if (![_root isKindOfClass:NSString.class] || ![_root hasPrefix:@"/"] ||
        [_root rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location != NSNotFound) return NO;
    int fd = directory_fd(_root);
    if (fd < 0) return NO;
    _profile = policy(fd);
    struct stat st;
    char physical[PATH_MAX];
    BOOL ok = [_profile[@"online"] boolValue] && !fstat(fd,&st) && !fcntl(fd,F_GETPATH,physical);
    close(fd);
    if (!ok || !(_root = [NSString stringWithUTF8String:physical])) return NO;
    _key = NSUUID.UUID.UUIDString;
    _recursive = [@YES isEqual:r[@"recursive"]];
    _records = [@{@"":record(st)} mutableCopy];
    _ancestors = [self ancestry:_root];
    order = [NSMutableArray new];
    pending = [NSMutableArray arrayWithObject:[@{@"path":@""} mutableCopy]];
    return YES;
}

// Discovery order groups siblings. Bound both metadata reads and parent walks.
// No descriptor survives a verification turn.
- (void)verifyPage {
    int fd = -1, parents = 0;
    NSString *parent = nil;
    for (int i = 0; i < 256 && checked < order.count; i++) {
        NSString *path = order[checked];
        NSString *relative = path.stringByDeletingLastPathComponent;
        if (![relative isEqual:parent]) {
            if (++parents > 16) break;
            if (fd >= 0) close(fd);
            parent = relative;
            fd = [self openFolder:parent];
        }
        struct stat st;
        if (fd < 0 || fstatat(fd,path.lastPathComponent.fileSystemRepresentation,&st,AT_SYMLINK_NOFOLLOW) ||
            ![record(st) isEqual:_records[path]]) {
            problem = @"Isi berubah";
            finished = YES;
            break;
        }
        checked++;
    }
    if (fd >= 0) close(fd);
    if (checked == order.count) finished = YES;
}

// A file can change between verification pages without changing its parent.
// Recheck the complete set in one time-limited turn under the pinned root.
// Like the mutation checks, this relies on a controlled local tree, not an
// atomic snapshot of arbitrary concurrent filesystem writers.
- (void)finishBefore:(double)limit {
    int root = [self openFolder:@""], fd = -1;
    NSString *parent = nil;
    struct stat st;
    for (NSString *path in order) {
        if (NSProcessInfo.processInfo.systemUptime >= limit) break;
        NSString *relative = path.stringByDeletingLastPathComponent;
        if (![relative isEqual:parent]) {
            if (fd >= 0) close(fd);
            parent = relative;
            fd = relative.length ? openat(root,relative.fileSystemRepresentation,
                O_SEARCH | O_DIRECTORY | O_NOFOLLOW_ANY | O_CLOEXEC) : dup(root);
            if (fd < 0 || fstat(fd,&st) || ![record(st) isEqual:_records[parent]]) {
                problem = @"Folder berubah";
                break;
            }
        }
        if (fstatat(fd,path.lastPathComponent.fileSystemRepresentation,&st,AT_SYMLINK_NOFOLLOW) ||
            ![record(st) isEqual:_records[path]]) {
            problem = @"Isi berubah";
            break;
        }
    }
    if (fd >= 0) close(fd);
    if (root < 0 || fstat(root,&st) || ![record(st) isEqual:_records[@""]]) problem = @"Akar berubah";
    if (root >= 0) close(root);
    if (NSProcessInfo.processInfo.systemUptime >= limit) problem = @"Batas waktu pemeriksaan";
}

- (NSDictionary *)next:(NSDictionary *)r {
    double limit = NSProcessInfo.processInfo.systemUptime + 1.5;
    NSMutableArray *rows = [NSMutableArray new];
    int access = [self openFolder:@""];
    if (access < 0 || (stream && ![policy(dirfd(stream)) isEqual:_profile])) {
        problem = @"Akses atau akar berubah";
        finished = YES;
        _plan = nil;
    }
    if (access >= 0) close(access);
    if ((!problem && finished) || ![@(page+1) isEqual:r[@"page"]] || [r[@"op"] isEqual:@"cancel"]) {
        problem = [r[@"op"] isEqual:@"cancel"] ? @"Dibatalkan" : @"Halaman hilang";
        finished = YES;
        _plan = nil;
    }
    // A page is a bounded amount of work, even for excluded entries.
    for (int i = 0; !finished && i < 16; i++) {
        if (!stream) {
            if (!pending.count) {
                [self verifyPage];
                break;
            }
            // Emit each recursive folder once, with its actual open result.
            NSMutableDictionary *directory = pending.lastObject;
            folder = directory[@"path"];
            if (folder.length) [rows addObject:directory];
            [pending removeLastObject];
            int fd = [self openFolder:folder];
            int reader = fd < 0 ? -1 : openat(fd,".",O_RDONLY | O_DIRECTORY);
            if (fd >= 0) close(fd);
            stream = reader < 0 ? NULL : fdopendir(reader);
            if (!stream) {
                if (reader >= 0) close(reader);
                problem = @"Folder tidak terbaca atau berubah";
                directory[@"issue"] = problem;
                continue;
            }
            names = [NSMutableDictionary new];
        }
        errno = 0;
        struct dirent *entry = readdir(stream);
        if (!entry) {
            if (errno) problem = @"Gagal membaca halaman";
            closedir(stream);
            stream = NULL;
            continue;
        }
        NSString *name = [NSString stringWithUTF8String:entry->d_name];
        if ([name isEqual:@"."] || [name isEqual:@".."]) continue;
        if (!component(name)) { problem = @"Nama tidak aman"; continue; }
        NSString *path = folder.length ? [folder stringByAppendingPathComponent:name] : name;
        struct stat st;
        if (_records.count >= 10000 || strlen(path.fileSystemRepresentation) >= PATH_MAX) {
            problem = @"Batas inventaris";
            finished = YES;
            break;
        }
        NSMutableDictionary *row = [@{@"path":path} mutableCopy];
        [rows addObject:row];
        NSString *fold = fold_name(name);
        if (names[fold]) {
            row[@"conflict"] = names[fold];
            row[@"issue"] = problem = @"Benturan nama";
        } else names[fold] = path;
        if (fstatat(dirfd(stream),entry->d_name,&st,AT_SYMLINK_NOFOLLOW) ||
            st.st_dev != [_records[@""][@"device"] intValue]) {
            row[@"issue"] = problem = @"Tidak terbaca atau lintas volume";
            continue;
        }
        if (!S_ISREG(st.st_mode) && !S_ISDIR(st.st_mode))
            row[@"issue"] = problem = @"Symlink atau file khusus dilewati";
        else if (S_ISDIR(st.st_mode) && _recursive) {
            [pending addObject:row];
            [rows removeLastObject];
        }
        [order addObject:path];
        _records[path] = record(st);
        [row addEntriesFromDictionary:_records[path]];
    }
    if (finished && !problem) [self finishBefore:limit];
    if (finished && stream) { closedir(stream); stream = NULL; }
    // Only a client that received this page can advance or prepare an effect.
    _key = NSUUID.UUID.UUIDString;
    page++;
    return @{@"id":_key,@"page":@(page),@"rows":rows,@"more":@(!finished),
        @"checking":@(!finished && checked > 0), @"complete":@(finished && !problem),@"reason":problem ?: @"", @"profile":_profile,@"root":_root};
}

- (NSDictionary *)detail:(NSString *)path {
    if (![_records[path][@"kind"] isEqual:@"File"] ||
        [_records[path][@"size"] longLongValue] > (64LL << 20)) return nil;
    int parent = [self openFolder:path.stringByDeletingLastPathComponent];
    if (parent < 0) return nil;
    int fd = openat(parent,path.lastPathComponent.fileSystemRepresentation,O_RDONLY | O_NOFOLLOW | O_NONBLOCK);
    close(parent);
    if (fd < 0) return nil;
    struct stat st;
    CC_SHA256_CTX hash;
    CC_SHA256_Init(&hash);
    unsigned char buf[65536], digest[CC_SHA256_DIGEST_LENGTH];
    char hex[65];
    BOOL ok = !fstat(fd,&st) && [record(st) isEqual:_records[path]];
    while (ok) {
        ssize_t n = read(fd,buf,sizeof buf);
        if (n <= 0) { ok = n == 0; break; }
        CC_SHA256_Update(&hash,buf,(CC_LONG)n);
    }
    ok = ok && !fstat(fd,&st) && [record(st) isEqual:_records[path]];
    close(fd);
    if (!ok) return nil;
    parent = [self openFolder:path.stringByDeletingLastPathComponent];
    if (parent < 0) return nil;
    ok = !fstatat(parent,path.lastPathComponent.fileSystemRepresentation,&st,AT_SYMLINK_NOFOLLOW) &&
        [record(st) isEqual:_records[path]];
    close(parent);
    if (!ok) return nil;
    CC_SHA256_Final(digest,&hash);
    for (int i = 0; i < CC_SHA256_DIGEST_LENGTH; i++) snprintf(hex+2*i,3,"%02x",digest[i]);
    return @{@"sha256":@(hex)};
}

- (BOOL)perform:(NSDictionary *)p apply:(BOOL)apply {
    NSString *action = p[@"action"], *path = p[@"path"];
    BOOL create = [action isEqual:@"mkdir"], remove = [action isEqual:@"delete"];
    if (!finished || problem || !_profile[@"root"] || ![_profile[@"writable"] boolValue] ||
        (!create && !remove && ![action isEqual:@"rename"])) return NO;
    NSString *name = remove ? nil : p[@"name"];
    if ((!remove && !component(name)) || ![path isKindOfClass:NSString.class] ||
        (create ? path.length != 0 : !path.length || !_records[path])) return NO;
    NSString *relative = create ? @"" : path.stringByDeletingLastPathComponent;
    NSString *old = create ? nil : path.lastPathComponent;
    NSString *parent = relative.length ? [_root stringByAppendingPathComponent:relative] : _root;
    int fd = [self openFolder:relative];
    if (fd < 0) return NO;
    struct stat dir, st;
    BOOL ok = !fstat(fd,&dir) && dir.st_uid == geteuid() && !(dir.st_mode & 0022) &&
        !faccessat(fd,".",W_OK | X_OK,0);
    ok = ok && [self controlled:relative];
    NSDictionary *slots = ok ? entries(fd) : nil;
    ok = slots && (!name || !slots[fold_name(name)]);
    BOOL directory = NO;
    if (ok && old) {
        ok = [slots[fold_name(old)] isEqual:old] &&
            !fstatat(fd,old.fileSystemRepresentation,&st,AT_SYMLINK_NOFOLLOW) &&
            [_records[path] isEqual:record(st)];
        directory = ok && S_ISDIR(st.st_mode);
        if (directory) {
            int child = [self openFolder:path];
            NSDictionary *items = child < 0 ? nil : entries(child);
            ok = items && items.count == 2;
            if (child >= 0) close(child);
        } else ok = ok && S_ISREG(st.st_mode) && st.st_nlink == 1;
    }
    NSDictionary *rights = ok ? mutation_claims(parent,old,old && !directory ? &st : NULL,name) : nil;
    sqlite3 *db = apply && rights ? copy_registry(true) : NULL;
    ok = (!apply || db) && claims_available(rights,db,nil);
    if (ok && apply) {
        int check = [self openFolder:relative];
        ok = check >= 0 && [self controlled:relative] && !fstat(fd,&dir) && [record(dir) isEqual:_records[relative]] &&
            (!old || (!fstatat(fd,old.fileSystemRepresentation,&st,AT_SYMLINK_NOFOLLOW) &&
                [_records[path] isEqual:record(st)]));
        if (check >= 0) close(check);
        if (ok && create) ok = !mkdirat(fd,name.fileSystemRepresentation,0700);
        else if (ok && remove) ok = !unlinkat(fd,old.fileSystemRepresentation,directory ? AT_REMOVEDIR : 0);
        else if (ok) ok = !renameatx_np(fd,old.fileSystemRepresentation,fd,name.fileSystemRepresentation,RENAME_EXCL);
    }
    if (db) { sql(db,"ROLLBACK"); sqlite3_close(db); }
    close(fd);
    return ok;
}

- (NSDictionary *)change:(NSDictionary *)r {
    NSDictionary *previous = _plan;
    _plan = nil;
    if ([r[@"op"] isEqual:@"applyFile"]) {
        if (![previous[@"token"] isEqual:r[@"token"]] || NSProcessInfo.processInfo.systemUptime >= _deadline ||
            r[@"approved"] != (__bridge id)kCFBooleanTrue || !consent(_profile,r) ||
            ([previous[@"action"] isEqual:@"delete"] && r[@"delete"] != (__bridge id)kCFBooleanTrue)) return nil;
        BOOL done = [self perform:previous apply:YES];
        problem = @"Muat ulang setelah tindakan";
        return done ? @{@"done":@YES} : nil;
    }
    if (![self perform:r apply:NO]) return nil;
    NSString *path = r[@"path"];
    _deadline = NSProcessInfo.processInfo.systemUptime + 300;
    _plan = @{@"token":NSUUID.UUID.UUIDString,@"action":r[@"action"],@"path":path,
        @"name":[r[@"action"] isEqual:@"delete"] ? @"" : r[@"name"],@"profile":_profile,
        @"root":_root,@"count":@1,@"bytes":_records[path][@"size"],@"recovery":@"Permanen, tanpa jaminan pemulihan"};
    return _plan;
}
@end

NSDictionary *inventory_request(NSDictionary *r) {
    static Inventory *scan;
    NSDictionary *error = @{@"error":@"Periksa akses dan revisi. Mulai pencarian baru."};
    if ([r[@"op"] isEqual:@"scan"]) {
        scan = [Inventory new];
        if (![scan start:r]) { scan = nil; return error; }
    } else if (![scan.key isEqual:r[@"id"]]) return error;
    if ([r[@"op"] isEqual:@"digest"]) {
        if (![r[@"path"] isKindOfClass:NSString.class]) return error;
        return [scan detail:r[@"path"]] ?: error;
    }
    if ([r[@"op"] isEqual:@"prepareFile"] || [r[@"op"] isEqual:@"applyFile"])
        return [scan change:r] ?: @{@"error":@"Tindakan ditahan. Periksa hak dan reservasi, tunggu atau tinjau ulang."};
    return [scan next:r];
}
