#import "public.h"
#import <AppKit/AppKit.h>
#include <CommonCrypto/CommonDigest.h>
#include <curl/curl.h>
#include <fcntl.h>
#include <sys/xattr.h>
#include <unistd.h>

static bool run(const char *format, ...) {
    va_list args;
    va_start(args, format);
    char *sql = sqlite3_vmprintf(format, args);
    va_end(args);
    bool ok = sql && execute(sql);
    sqlite3_free(sql);
    return ok;
}

static sqlite3_stmt *query(const char *sql, Number id) {
    sqlite3_stmt *s = NULL;
    if (!sqlite3_prepare_v2(store, sql, -1, &s, NULL) &&
        !sqlite3_bind_int64(s, 1, id) && sqlite3_step(s) == SQLITE_ROW) return s;
    sqlite3_finalize(s);
    return NULL;
}

static NSString *field(sqlite3_stmt *s, int column) {
    const char *value = (const char *)sqlite3_column_text(s, column);
    return value && strlen(value) == (size_t)sqlite3_column_bytes(s, column) ?
        [NSString stringWithUTF8String:value] : nil;
}

static bool clean(NSString *s) {
    return [s isKindOfClass:NSString.class] && s.length <= 4096 &&
        [s rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location == NSNotFound;
}

NSURL *public_url(NSString *input) {
    if (!clean(input) || [input containsString:@"\\"] ||
        [input rangeOfCharacterFromSet:NSCharacterSet.whitespaceCharacterSet].location != NSNotFound) return nil;
    NSURLComponents *c = [NSURLComponents componentsWithString:input];
    if (![@[@"http",@"https"] containsObject:c.scheme.lowercaseString] ||
        !c.host.length || c.user || c.password || c.port.integerValue > 65535 ||
        (c.port && c.port.integerValue <= 0)) return nil;
    c.scheme = c.scheme.lowercaseString;
    c.host = c.host.lowercaseString;
    c.fragment = nil;
    return c.URL;
}

static NSString *workPath(NSString *name) {
    return [[NSFileManager.defaultManager.currentDirectoryPath stringByAppendingPathComponent:@"work"]
            stringByAppendingPathComponent:name];
}

static bool slot(NSString *name) {
    return clean(name) && name.length && ![name hasPrefix:@"."] &&
        ![name containsString:@"/"] && ![name containsString:@":"] &&
        [name lengthOfBytesUsingEncoding:NSUTF8StringEncoding] <= 255;
}

static bool receipt(Number id, NSString *owner, NSDictionary *rights) {
    if (!rights.count || !check_rights()) return false;
    sqlite3_stmt *s = NULL;
    if (sqlite3_prepare_v2(store, "SELECT owner,resource,access,generation FROM reservations WHERE download=?",
                           -1, &s, NULL)) return false;
    sqlite3_bind_int64(s, 1, id);
    NSMutableDictionary *remaining = [rights mutableCopy];
    int rc;
    while ((rc = sqlite3_step(s)) == SQLITE_ROW) {
        NSString *key = field(s, 1);
        if (![owner isEqual:field(s, 0)] || !key || ![remaining[key] isEqual:@(sqlite3_column_int(s, 2))] ||
            sqlite3_column_int64(s, 3) != 1) break;
        [remaining removeObjectForKey:key];
    }
    sqlite3_finalize(s);
    return rc == SQLITE_DONE && remaining.count == 0;
}

static bool hold(Number id, const char *reason) {
    return run("UPDATE downloads SET state='waiting',reason=%Q,version=version+1 WHERE id=%lld AND state!='done'", reason, id);
}

// The commit following rename is also the recovery path. A ready intent
// binds both names, both parent and file identities, and the flushed digest.
static bool unchanged(const struct stat *a, const struct stat *b) {
    return a->st_dev == b->st_dev && a->st_ino == b->st_ino && a->st_size == b->st_size &&
        a->st_ctimespec.tv_sec == b->st_ctimespec.tv_sec && a->st_ctimespec.tv_nsec == b->st_ctimespec.tv_nsec;
}

// In this scope a complete representation has one contiguous receipt.
static bool coverage(Number id, Number length, NSString *digest) {
    sqlite3_stmt *s = query("SELECT count(*),start,length,sha256 FROM segments WHERE download=?", id);
    if (!s) return false;
    bool ok = length == 0 ? sqlite3_column_int64(s, 0) == 0 :
        sqlite3_column_int64(s, 0) == 1 && sqlite3_column_int64(s, 1) == 0 &&
        sqlite3_column_int64(s, 2) == length && [digest isEqual:field(s, 3)];
    sqlite3_finalize(s);
    return ok;
}

static bool publish(Number id, const struct stat *verified) {
    sqlite3_stmt *s = query("SELECT folder,p.device,p.inode,filename,owner,digest,publisher,"
        "name,d.device,d.inode,d.length,d.progress,d.size,d.generation,d.state,d.reason "
        "FROM public_files p JOIN downloads d ON d.id=p.download WHERE download=?", id);
    if (!s) return false;
    NSString *folder = field(s, 0), *name = field(s, 3), *owner = field(s, 4);
    NSString *digest = field(s, 5), *publisher = field(s, 6), *part = field(s, 7);
    NSString *state = field(s, 14), *reason = field(s, 15);
    Number device = sqlite3_column_int64(s, 1), parent = sqlite3_column_int64(s, 2);
    Number dev = sqlite3_column_int64(s, 8), ino = sqlite3_column_int64(s, 9);
    Number length = sqlite3_column_int64(s, 10), progress = sqlite3_column_int64(s, 11);
    Number size = sqlite3_column_int64(s, 12), generation = sqlite3_column_int64(s, 13);
    sqlite3_finalize(s);
    if (!slot(name) || !slot(part) || !folder.isAbsolutePath || !owner.length) return false;
    // No stream is permitted before the registration acknowledgement.
    // An interrupted preparation can have either zero or all remote markers.
    if ([reason isEqual:@"registering"] && [state isEqual:@"waiting"] && !digest && !length)
        return release_rights(id, owner) && hold(id, "restart");
    if ([state isEqual:@"done"]) {
        sqlite3_stmt *proof = query("SELECT 1 FROM artifacts a JOIN evaluations e ON e.artifact=a.id "
            "AND e.generation=a.generation JOIN downloads d ON d.id=a.download AND d.generation=a.generation "
            "WHERE d.id=? AND e.rule=0 AND e.version=1 AND e.outcome=0 AND NOT EXISTS "
            "(SELECT 1 FROM plans WHERE artifact=a.id)", id);
        if (!proof) return false;
        sqlite3_finalize(proof);
        return release_rights(id, owner);
    }
    NSString *work = workPath(part), *final = [folder stringByAppendingPathComponent:name];
    int dir = open(folder.fileSystemRepresentation, O_DIRECTORY | O_NOFOLLOW_ANY);
    struct stat st, before, after;
    if (dir < 0 || fstat(dir, &st) || st.st_dev != device || st.st_ino != (ino_t)parent) {
        if (dir >= 0) close(dir);
        return false;
    }
    int fd = open(work.fileSystemRepresentation, O_RDONLY | O_NOFOLLOW_ANY | O_NONBLOCK);
    bool moved = fd < 0 && errno == ENOENT && digest;
    if (moved) fd = openat(dir, name.fileSystemRepresentation, O_RDONLY | O_NOFOLLOW | O_NONBLOCK);
    bool ok = fd >= 0 && !fstat(fd, &before) && S_ISREG(before.st_mode) &&
        before.st_nlink == 1 && before.st_uid == geteuid() && !(before.st_mode & 077) &&
        before.st_dev == dev && before.st_ino == (ino_t)ino && before.st_size >= length;
    if (ok && !digest) ok = ranges(fd, id, length, progress);
    if (ok && digest) ok = length == progress && length == size && before.st_size == length &&
        (!publisher || [publisher isEqual:digest]) && coverage(id, length, digest) &&
        (verified ? unchanged(verified, &before) : matches(fd, 0, length, digest.UTF8String));
    sqlite3 *registry = ok ? lock_registry(false) : NULL;
    ok = ok && registry && receipt(id, owner, public_rights(work, final, &before)) &&
        !fstat(fd, &after) && after.st_ctimespec.tv_sec == before.st_ctimespec.tv_sec &&
        after.st_ctimespec.tv_nsec == before.st_ctimespec.tv_nsec;
    bool conflict = ok && !moved && !fstatat(dir, name.fileSystemRepresentation, &st, AT_SYMLINK_NOFOLLOW);
    bool frozen = !moved && [reason isEqual:@"slot"];
    if (ok && digest && !conflict && !frozen && ![state isEqual:@"paused"]) {
        if (!moved) {
            ok = !renameatx_np(AT_FDCWD, work.fileSystemRepresentation, dir,
                               name.fileSystemRepresentation, RENAME_EXCL);
            if (!ok && errno == EEXIST) conflict = true;
            if (ok) test_stop("renamed");
        }
        ok = ok && !fsync(dir) && !lstat(final.fileSystemRepresentation, &st) &&
            st.st_dev == dev && st.st_ino == (ino_t)ino && st.st_nlink == 1 && st.st_size == length &&
            st.st_mtimespec.tv_sec == before.st_mtimespec.tv_sec &&
            st.st_mtimespec.tv_nsec == before.st_mtimespec.tv_nsec;
    }
    sqlite3_close(registry);
    if (fd >= 0) close(fd);
    close(dir);
    if (ok && (frozen || [state isEqual:@"paused"])) return true;
    if (conflict) return [reason isEqual:@"slot"] || hold(id, "slot");
    if (!ok) return false;
    if (!digest) return [state isEqual:@"waiting"] || [state isEqual:@"paused"] || hold(id, "restart");
    const char *path = final.fileSystemRepresentation;
    ok = execute("BEGIN IMMEDIATE") &&
        run("INSERT INTO artifacts(download,path,device,inode,generation,length,sha256)"
            " VALUES(%lld,%Q,%lld,%lld,%lld,%lld,%Q)", id, path, dev, ino, generation, length, digest.UTF8String) &&
        execute("INSERT OR IGNORE INTO rules VALUES(0,1,x'00')") &&
        run("INSERT INTO evaluations SELECT id,generation,0,1,0 FROM artifacts WHERE download=%lld AND generation=%lld;"
            "INSERT INTO history(time,source,size,path,result) VALUES(unixepoch(),%Q,%lld,%Q,1);"
            "UPDATE downloads SET state='done',reason=NULL,version=version+1 WHERE id=%lld",
            id, generation, publisher ? "publisher" : "transport", length, path, id) && execute("COMMIT");
    if (!ok) {
        execute("ROLLBACK");
        return false;
    }
    test_stop("evaluated");
    return release_rights(id, owner);
}

static bool recover_phase(const char *sql) {
    Number last = 0;
    while (true) {
        @autoreleasepool {
            sqlite3_stmt *s = query(sql, last);
            if (!s) return false;
            last = sqlite3_column_int64(s, 0);
            sqlite3_finalize(s);
            if (!last) return true;
            if (!publish(last, NULL)) return false;
        }
    }
}

bool recover_public(void) {
    // Settle every interrupted cross-database commit before receipt() checks
    // the whole registry, including owners with larger download identifiers.
    return recover_phase("SELECT coalesce(min(download),0) FROM public_files JOIN downloads ON id=download "
                         "WHERE released=0 AND download>? AND (state='done' OR (state='waiting' AND reason='registering'))") &&
        recover_phase("SELECT coalesce(min(download),0) FROM public_files WHERE released=0 AND download>?");
}

bool reveal_public(Number id) {
    @autoreleasepool {
        sqlite3_stmt *s = query("SELECT a.path,a.device,a.inode,a.length FROM artifacts a "
            "JOIN downloads d ON d.id=a.download AND d.generation=a.generation AND d.state='done' "
            "JOIN history h ON h.path=a.path WHERE a.download=?", id);
        if (!s) return false;
        NSString *path = field(s, 0);
        int fd = path ? open(path.fileSystemRepresentation, O_RDONLY | O_NOFOLLOW_ANY | O_NONBLOCK) : -1;
        struct stat st;
        bool ok = fd >= 0 && !fstat(fd, &st) && S_ISREG(st.st_mode) &&
            st.st_dev == sqlite3_column_int64(s, 1) && st.st_ino == (ino_t)sqlite3_column_int64(s, 2) &&
            st.st_size == sqlite3_column_int64(s, 3) && st.st_nlink == 1 && st.st_uid == geteuid();
        // Finder selects the recorded object. This action neither consumes
        // its contents nor authorizes a transfer or execution.
        if (fd >= 0) close(fd);
        sqlite3_finalize(s);
        if (ok && !testing) [NSWorkspace.sharedWorkspace activateFileViewerSelectingURLs:@[[NSURL fileURLWithPath:path]]];
        return ok;
    }
}

@interface PublicStream : NSObject {
@public
    CURL *easy;
    int fd;
    Number identifier, bytes, saved, timestamp;
    CC_SHA256_CTX hash;
    NSString *publisher;
    BOOL paused, verifying;
    struct stat original;
    Number offset;
    NSString *expected;
    CC_SHA256_CTX readback;
    NSString *unregistered;
}
@end
@implementation PublicStream
- (void)dealloc {
    if (easy) curl_easy_cleanup(easy);
    if (fd >= 0 && unregistered) {
        struct stat opened, path;
        if (!fstat(fd, &opened) && !lstat(unregistered.fileSystemRepresentation, &path) &&
            unchanged(&opened, &path) && !opened.st_size && opened.st_nlink == 1)
            unlink(unregistered.fileSystemRepresentation);
    }
    if (fd >= 0) close(fd);
}
@end

static CURLM *multi;
static NSMutableArray<PublicStream *> *streams;

static NSString *hexDigest(const unsigned char *digest) {
    char hex[65];
    for (int i = 0; i < 32; i++) snprintf(hex + i * 2, 3, "%02x", digest[i]);
    return [NSString stringWithUTF8String:hex];
}

static Number now(void) { return clock_gettime_nsec_np(CLOCK_MONOTONIC) / 1000000; }

static bool checkpoint(PublicStream *stream, bool complete) {
    Number length = stream->bytes, id = stream->identifier;
    unsigned char bytes[32];
    CC_SHA256_CTX copy = stream->hash;
    CC_SHA256_Final(bytes, &copy);
    NSString *digest = hexDigest(bytes);
    curl_off_t expected = -1;
    curl_easy_getinfo(stream->easy, CURLINFO_CONTENT_LENGTH_DOWNLOAD_T, &expected);
    if (fsync(stream->fd) || (complete && ((expected >= 0 && length != expected) ||
        (stream->publisher && ![stream->publisher isEqual:digest])))) return false;
    if (complete) {
        stream->expected = digest;
        char origin[128];
        snprintf(origin, sizeof origin, "0081;%lx;BDSM;", (unsigned long)time(NULL));
        if (fsetxattr(stream->fd, "com.apple.quarantine", origin, strlen(origin), 0, 0) && errno != ENOTSUP)
            return false;
        if (fsync(stream->fd)) return false;
    }
    bool ok = execute("BEGIN IMMEDIATE") &&
        (!length || run("INSERT OR REPLACE INTO segments VALUES(%lld,0,%lld,%Q)", id, length, digest.UTF8String)) &&
        run("UPDATE downloads SET length=%lld,progress=%lld,size=nullif(%lld,-1),version=version+1 WHERE id=%lld",
            length, length, complete ? length : (Number)expected, id) &&
        (!complete || run("UPDATE public_files SET digest=%Q,publisher=%Q WHERE download=%lld",
                          digest.UTF8String, stream->publisher.UTF8String, id)) && execute("COMMIT");
    if (!ok) execute("ROLLBACK");
    stream->saved = length;
    stream->timestamp = now();
    return ok;
}

static size_t receive_bytes(char *data, size_t unit, size_t count, void *context) {
    PublicStream *stream = (__bridge PublicStream *)context;
    size_t n = unit * count;
    long code = 0;
    curl_easy_getinfo(stream->easy, CURLINFO_RESPONSE_CODE, &code);
    if (code != 200 || (testing && getenv("BDSM_TEST_FULL")) ||
        write(stream->fd, data, n) != (ssize_t)n) return 0;
    stream->bytes += n;
    CC_SHA256_Update(&stream->hash, data, (CC_LONG)n);
    if ((stream->bytes - stream->saved >= 16777216 || now() - stream->timestamp >= 2000) &&
        !checkpoint(stream, false)) return 0;
    return n;
}

static size_t header(char *data, size_t unit, size_t count, void *context) {
    PublicStream *stream = (__bridge PublicStream *)context;
    size_t n = unit * count;
    NSString *line = [[NSString alloc] initWithBytes:data length:n encoding:NSISOLatin1StringEncoding];
    NSRange colon = [line rangeOfString:@":"];
    if (colon.location == NSNotFound) return n;
    NSString *key = [line substringToIndex:colon.location].lowercaseString;
    NSString *value = [[line substringFromIndex:colon.location + 1]
                       stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if ([key isEqual:@"content-range"] ||
        ([key isEqual:@"content-encoding"] && ![value.lowercaseString isEqual:@"identity"])) return 0;
    if ([key isEqual:@"digest"] || [key isEqual:@"content-digest"]) {
        BOOL found = NO;
        for (NSString *item in [value componentsSeparatedByString:@","]) {
            NSString *v = [item stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
            if (![v.lowercaseString hasPrefix:@"sha-256="]) continue;
            v = [v substringFromIndex:8];
            if ([v hasPrefix:@":"] && [v hasSuffix:@":"] && v.length > 2)
                v = [v substringWithRange:NSMakeRange(1, v.length - 2)];
            NSData *digest = [[NSData alloc] initWithBase64EncodedString:v options:0];
            if (digest.length != 32) return 0;
            NSString *hex = hexDigest(digest.bytes);
            if (stream->publisher && ![stream->publisher isEqual:hex]) return 0;
            stream->publisher = hex;
            found = YES;
        }
        if (!found) return 0;
    }
    return n;
}

static const char *begin(NSDictionary *options, Number *id) {
    NSURL *url = public_url(options[@"url"]);
    NSString *folder = options[@"folder"], *name = options[@"name"], *tag = options[@"tag"];
    NSString *category = options[@"category"], *priority = options[@"priority"];
    if (!url || !slot(name) || !clean(folder) || !folder.isAbsolutePath || !clean(category) ||
        !clean(tag) || ![@[@"Normal",@"Tinggi",@"Rendah"] containsObject:priority]) return "invalid";
    if ([url.scheme isEqual:@"http"] && ![@YES isEqual:options[@"http"]]) return "insecure";
    NSString *revision = opaque(url.absoluteString);
    char sql[256];
    snprintf(sql, sizeof sql, "SELECT coalesce(max(id),0) FROM downloads WHERE revision='%s'", revision.UTF8String);
    Number previous = scalar(sql);
    if (previous < 0) return "save-failed";
    if (previous && ![@(previous) isEqual:options[@"duplicate"]]) {
        *id = previous;
        return "duplicate";
    }
    struct stat parent, file;
    int dir = open(folder.fileSystemRepresentation, O_DIRECTORY | O_NOFOLLOW_ANY);
    if (dir < 0) return "folder";
    char physical[PATH_MAX];
    bool valid = !fstat(dir, &parent) && !fcntl(dir, F_GETPATH, physical) &&
        fstatat(dir, name.fileSystemRepresentation, &file, AT_SYMLINK_NOFOLLOW) && errno == ENOENT;
    close(dir);
    if (!valid) return "occupied";
    folder = [NSString stringWithUTF8String:physical];
    if (!folder || [folder hasPrefix:NSFileManager.defaultManager.currentDirectoryPath]) return "folder";
    NSString *owner = NSUUID.UUID.UUIDString, *part = [owner stringByAppendingString:@".part"];
    NSString *work = workPath(part), *final = [folder stringByAppendingPathComponent:name];
    if (!multi) {
        multi = curl_multi_init();
        streams = [NSMutableArray new];
    }
    if (!multi || streams.count >= 16) return "unavailable";
    PublicStream *stream = [PublicStream new];
    stream->fd = open(work.fileSystemRepresentation, O_CREAT | O_EXCL | O_RDWR | O_NOFOLLOW_ANY, 0600);
    stream->unregistered = work;
    if (stream->fd < 0 || fstat(stream->fd, &file) || file.st_dev != parent.st_dev) return "folder";
    stream->easy = curl_easy_init();
    CURL *easy = stream->easy;
    if (!easy || curl_easy_setopt(easy, CURLOPT_URL, url.absoluteString.UTF8String) ||
        curl_easy_setopt(easy, CURLOPT_DISALLOW_USERNAME_IN_URL, 1L) ||
        curl_easy_setopt(easy, CURLOPT_PROXY, "") ||
        curl_easy_setopt(easy, CURLOPT_CONNECTTIMEOUT, 15L) ||
        curl_easy_setopt(easy, CURLOPT_LOW_SPEED_LIMIT, 1L) ||
        curl_easy_setopt(easy, CURLOPT_LOW_SPEED_TIME, 60L) ||
        curl_easy_setopt(easy, CURLOPT_WRITEFUNCTION, receive_bytes) ||
        curl_easy_setopt(easy, CURLOPT_WRITEDATA, (__bridge void *)stream) ||
        curl_easy_setopt(easy, CURLOPT_HEADERFUNCTION, header) ||
        curl_easy_setopt(easy, CURLOPT_HEADERDATA, (__bridge void *)stream) ||
        curl_easy_setopt(easy, CURLOPT_PRIVATE, (__bridge void *)stream)) return "unavailable";
    sqlite3 *db = lock_registry(true);
    if (!db) return "occupied";
    struct stat current;
    if (!lstat(final.fileSystemRepresentation, &current) || errno != ENOENT) {
        sqlite3_close(db);
        return "occupied";
    }
    bool ok = execute("BEGIN IMMEDIATE") &&
        run("INSERT INTO downloads(revision,representation,name,device,inode,length,state,reason)"
            " VALUES(%Q,'identity',%Q,%lld,%lld,0,'waiting','registering')", revision.UTF8String, part.UTF8String,
            (Number)file.st_dev, (Number)file.st_ino);
    *id = sqlite3_last_insert_rowid(store);
    ok = ok && run("INSERT INTO public_files(download,folder,device,inode,filename,category,tag,priority,owner)"
                   " VALUES(%lld,%Q,%lld,%lld,%Q,%Q,%Q,%Q,%Q)", *id, folder.UTF8String,
                   (Number)parent.st_dev, (Number)parent.st_ino, name.UTF8String, category.UTF8String,
                   tag.UTF8String, priority.UTF8String, owner.UTF8String) &&
        apply_rights(db, *id, owner, public_rights(work, final, &file)) &&
        execute("COMMIT");
    if (!ok) {
        sqlite3_close(db);
        execute("ROLLBACK");
        return "occupied";
    }
    stream->unregistered = nil;
    test_stop("registering");
    ok = !(testing && getenv("BDSM_TEST_REGISTRY_FAIL")) && !sqlite3_exec(db, "COMMIT", NULL, NULL, NULL);
    sqlite3_close(db);
    test_stop("registered");
    if (!ok) {
        if (!release_rights(*id, owner) || !hold(*id, "restart")) return "save-failed";
        return "occupied";
    }
    if (!receipt(*id, owner, public_rights(work, final, &file)) ||
        !run("UPDATE downloads SET state='active',reason=NULL WHERE id=%lld", *id)) return "save-failed";
    stream->identifier = *id;
    CC_SHA256_Init(&stream->hash);
    stream->timestamp = now();
    [streams addObject:stream];
    if (curl_multi_add_handle(multi, easy)) {
        [streams removeObject:stream];
        hold(*id, "network");
        return "unavailable";
    }
    return NULL;
}

const char *start_public(const void *payload, size_t size, Number *id) {
    @autoreleasepool {
        NSData *data = [NSData dataWithBytes:payload length:size];
        NSObject *obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        return [obj isKindOfClass:NSDictionary.class] ? begin((NSDictionary *)obj, id) : "invalid";
    }
}

bool public_live(Number id) {
    for (PublicStream *s in streams) if (s->identifier == id) return true;
    return false;
}

bool pause_public(Number id, bool paused) {
    for (PublicStream *s in streams) {
        if (s->identifier == id) {
            if (!s->verifying && curl_easy_pause(s->easy, paused ? CURLPAUSE_RECV : CURLPAUSE_CONT)) return false;
            s->paused = paused;
        }
    }
    return true;
}

// Yield to the local socket after each block. A completed curl handle is
// detached while its descriptor remains pinned through the final check.
static bool verify_step(PublicStream *s) {
    unsigned char buffer[256 * 1024];
    Number remaining = s->bytes - s->offset;
    if (remaining) {
        size_t limit = testing && getenv("BDSM_TEST_SLOW_VERIFY") ? 4096 : sizeof buffer;
        ssize_t count = pread(s->fd, buffer, MIN((Number)limit, remaining), s->offset);
        if (count <= 0) { hold(s->identifier, "read"); return false; }
        CC_SHA256_Update(&s->readback, buffer, (CC_LONG)count);
        s->offset += count;
        if (s->offset < s->bytes) return true;
    }
    unsigned char digest[32];
    CC_SHA256_Final(digest, &s->readback);
    if (![s->expected isEqual:hexDigest(digest)] || !publish(s->identifier, &s->original))
        hold(s->identifier, "slot");
    return false;
}

bool pump_public(void) {
    @autoreleasepool {
        if (!streams.count) return false;
        for (PublicStream *s in [streams copy]) {
            if (s->verifying && !s->paused && !verify_step(s)) {
                [streams removeObject:s];
            }
        }
        int running, pending;
        CURLMcode result = curl_multi_perform(multi, &running);
        CURLMsg *msg;
        while ((msg = curl_multi_info_read(multi, &pending))) {
            if (msg->msg != CURLMSG_DONE) continue;
            void *context = NULL;
            curl_easy_getinfo(msg->easy_handle, CURLINFO_PRIVATE, &context);
            PublicStream *s = (__bridge PublicStream *)context;
            long code = 0;
            curl_easy_getinfo(s->easy, CURLINFO_RESPONSE_CODE, &code);
            bool ready = msg->data.result == CURLE_OK && code == 200 && checkpoint(s, true);
            curl_multi_remove_handle(multi, s->easy);
            if (ready && !fstat(s->fd, &s->original)) {
                test_stop("verified");
                CC_SHA256_Init(&s->readback);
                s->verifying = YES;
            } else {
                hold(s->identifier, "response");
                [streams removeObject:s];
            }
        }
        if (result != CURLM_OK) stop_public();
        return streams.count > 0;
    }
}

void stop_public(void) {
    for (PublicStream *s in streams) {
        if (!s->verifying) {
            curl_multi_remove_handle(multi, s->easy);
            checkpoint(s, false);
        }
        if (!s->paused) hold(s->identifier, "restart");
    }
    [streams removeAllObjects];
    if (multi) curl_multi_cleanup(multi);
    multi = NULL;
}
