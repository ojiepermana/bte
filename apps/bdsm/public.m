#import "public.h"
#import "queue.h"
#import <SystemConfiguration/SystemConfiguration.h>
#include <netinet/in.h>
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

static sqlite3_stmt *lookup(const char *sql, Number id, Number offset) {
    sqlite3_stmt *s = NULL;
    if (!sqlite3_prepare_v2(store, sql, -1, &s, NULL) &&
        !sqlite3_bind_int64(s, 1, id) && (sqlite3_bind_parameter_count(s) == 1 || !sqlite3_bind_int64(s, 2, offset)) &&
        sqlite3_step(s) == SQLITE_ROW) return s;
    sqlite3_finalize(s);
    return NULL;
}

static sqlite3_stmt *query(const char *sql, Number id) { return lookup(sql, id, 0); }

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

// The destination can disappear during cancellation. Only the private work
// object may be removed, and only while its own reservation still matches.
static bool discardWork(Number id, NSString *part, Number dev, ino_t ino, NSString *owner) {
    NSString *work = workPath(part);
    int fd = open(work.fileSystemRepresentation, O_RDONLY | O_NOFOLLOW_ANY | O_NONBLOCK);
    bool absent = fd < 0 && errno == ENOENT;
    struct stat file, path;
    bool safe = fd >= 0 && !fstat(fd, &file) && file.st_dev == dev && file.st_ino == ino &&
        S_ISREG(file.st_mode) && file.st_nlink == 1 && file.st_uid == geteuid() && !(file.st_mode & 077) &&
        protects_work(id, work.fileSystemRepresentation, &file) && check_rights() &&
        !lstat(work.fileSystemRepresentation, &path) && unchanged(&file, &path) &&
        !unlink(work.fileSystemRepresentation);
    if (fd >= 0) close(fd);
    if (!safe && !absent) return false;
    return hold(id, "cancelled") && release_rights(id, owner);
}

// Only an explicit command passes an output for conflicts. Never persist an
// unfrozen state before the exclusive rename has actually succeeded.
static bool publish(Number id, const struct stat *verified, bool *occupied) {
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
    if ([reason isEqual:@"discarding"]) {
        // Keep the cancellation and the claim if evidence is unavailable.
        discardWork(id, part, dev, ino, owner);
        return true;
    }
    if ([reason isEqual:@"cancelled"]) return release_rights(id, owner);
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
    bool frozen = !occupied && !moved && ([reason isEqual:@"slot"] || [state isEqual:@"paused"]);
    if (ok && digest && !conflict && !frozen) {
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
    if (ok && frozen) return true;
    if (conflict && occupied) {
        *occupied = true;
        return false;
    }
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
            if (!publish(last, NULL, NULL)) return false;
        }
    }
}

bool recover_public(void) {
    // Settle every interrupted cross-database commit before receipt() checks
    // the whole registry, including owners with larger download identifiers.
    return load_policy() && recover_phase("SELECT coalesce(min(download),0) FROM public_files JOIN downloads ON id=download "
                         "WHERE released=0 AND download>? AND (state='done' OR reason='cancelled' OR (state='waiting' AND reason='registering'))") &&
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

#include "dropbox.inc"
#include "segments.inc"

static const char *begin(NSDictionary *options, Number *id, NSDictionary *site) {
    NSURL *url = site ? contentURL() : public_url(options[@"url"]);
    NSString *folder = options[@"folder"], *name = options[@"name"], *tag = options[@"tag"];
    NSString *category = options[@"category"], *priority = options[@"priority"];
    if (!url || !slot(name) || !clean(folder) || !folder.isAbsolutePath || !clean(category) ||
        !clean(tag) || ![@[@"Normal",@"Tinggi",@"Rendah"] containsObject:priority]) return "invalid";
    if (!site && [url.scheme isEqual:@"http"] && ![@YES isEqual:options[@"http"]]) return "insecure";
    NSString *revision = site ? site[@"rev"] : opaque(url.absoluteString);
    char sql[256];
    snprintf(sql, sizeof sql, "SELECT coalesce(max(id),0) FROM downloads WHERE account IS NULL AND revision='%s'", revision.UTF8String);
    Number previous = site ? 0 : scalar(sql);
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
    NSString *profile = NSFileManager.defaultManager.currentDirectoryPath;
    if (!folder || [profile isEqual:@"/"] || [folder isEqual:profile] ||
        [folder hasPrefix:[profile stringByAppendingString:@"/"]]) return "folder";
    NSString *owner = NSUUID.UUID.UUIDString, *part = [owner stringByAppendingString:@".part"];
    NSString *work = workPath(part), *final = [folder stringByAppendingPathComponent:name];
    if (!prepare()) return "unavailable";
    PublicStream *stream = [PublicStream new];
    stream->fd = open(work.fileSystemRepresentation, O_CREAT | O_EXCL | O_RDWR | O_NOFOLLOW_ANY, 0600);
    stream->unregistered = work;
    if (stream->fd < 0 || fstat(stream->fd, &file) || file.st_dev != parent.st_dev) return "folder";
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
    if (ok && site) ok = run("UPDATE downloads SET account=%lld,size=%lld WHERE id=%lld",
        [site[@"account"] longLongValue], [site[@"size"] longLongValue], *id);
    ok = ok && run("INSERT INTO public_files(download,folder,device,inode,filename,category,tag,priority,owner)"
                   " VALUES(%lld,%Q,%lld,%lld,%Q,%Q,%Q,%Q,%Q)", *id, folder.UTF8String,
                   (Number)parent.st_dev, (Number)parent.st_ino, name.UTF8String, category.UTF8String,
                   tag.UTF8String, priority.UTF8String, owner.UTF8String) &&
        (!site || run("INSERT INTO dropbox_files VALUES(%lld,%Q,%Q)", *id,
                       [site[@"id"] UTF8String], [site[@"content_hash"] UTF8String])) &&
        run("INSERT INTO http_queue(download) VALUES(%lld)", *id) &&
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
        !run("UPDATE downloads SET state='queued',reason=NULL WHERE id=%lld", *id)) return "save-failed";
    stream->identifier = *id;
    if (site) {
        bindSite(stream, site);
        gap(stream, 0, stream->total);
        stream->completeProbe = !stream->total;
    }
    activate(stream, url, folder, work, parent, priority);
    return NULL;
}

const char *start_public(const void *payload, size_t size, Number *id) {
    @autoreleasepool {
        NSData *data = [NSData dataWithBytes:payload length:size];
        NSObject *obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        return [obj isKindOfClass:NSDictionary.class] ? begin((NSDictionary *)obj, id, nil) : "invalid";
    }
}

bool public_live(Number id) {
    for (PublicStream *s in streams) if (s->identifier == id) return true;
    return false;
}

// Paused jobs own no network slots. Keep the approved URL only for this
// worker lifetime. Resume must reopen and revalidate every local receipt.
static NSMutableDictionary<NSNumber *, NSURL *> *pausedSources;

static bool completed(PublicStream *s, Request *r, long code) {
    if (s->site && code != 206) return false;
    if (code == 200) {
        if (s->validator || r->fields[@"content-range"]) return false;
        s->publisher = r->digest;
        if (!checkpoint(s, true)) return false;
        test_stop("verified");
    } else if (code == 206) {
        if (!acceptRange(s, r)) return false;
        if (!s->validator || s->bytes < s->total) return true;
    } else if (code != 416 || !s->validator || s->bytes != s->total ||
               ![s->validator isEqual:r->fields[@"etag"]] ||
               ![r->fields[@"content-range"] isEqual:[NSString stringWithFormat:@"bytes */%lld", s->total]])
        return false;
    if (s->active.count || s->holes.count || fstat(s->fd, &s->original)) return false;
    CC_SHA256_Init(&s->readback);
    s->verifying = YES;
    return true;
}

static void expiredAccess(NSDictionary *snapshot);

int pump_public(void) {
    @autoreleasepool {
        if (!streams.count) return false;
        for (PublicStream *s in [streams copy]) {
            if (sleepTime() - s->slept >= 100) removeStream(s, "sleep");
            else if (s->verifying) {
                if (!verify_step(s)) removeStream(s, "read");
            } else if (s->single && s->bytes > s->saved && now() - s->timestamp >= 2000) {
                if (!checkpoint(s, false)) removeStream(s, "disk");
                else s->idleFlush = YES;
            }
        }
        admit();
        for (NSInteger priority = 1; priority >= -1; priority--)
            for (PublicStream *s in [streams copy]) if (s->priority == priority) schedule(s);
        int running, pending;
        CURLMcode result = curl_multi_perform(multi, &running);
        CURLMsg *msg;
        while ((msg = curl_multi_info_read(multi, &pending))) {
            if (msg->msg != CURLMSG_DONE) continue;
            void *context = NULL;
            curl_easy_getinfo(msg->easy_handle, CURLINFO_PRIVATE, &context);
            Request *r = (__bridge Request *)context;
            PublicStream *s = r->job;
            long code = 0;
            curl_easy_getinfo(r->easy, CURLINFO_RESPONSE_CODE, &code);
            CURLcode status = msg->data.result;
            curl_multi_remove_handle(multi, r->easy);
            [s->active removeObject:r];
            if (code == 401 && s->site) expiredAccess(s->site);
            bool transient = code == 429 || code == 503 ||
                ((code == 0 || code == 200 || code == 206) &&
                 (status == CURLE_OPERATION_TIMEDOUT || status == CURLE_RECV_ERROR ||
                  status == CURLE_GOT_NOTHING || status == CURLE_COULDNT_CONNECT));
            if (r->chargedRetry && (code == 401 || code == 403)) {
                bool saved = execute("BEGIN IMMEDIATE") &&
                    run("UPDATE http_queue SET attempts=attempts-1 WHERE download=%lld", s->identifier) &&
                    hold(s->identifier, code == 401 ? "login" : "denied") && execute("COMMIT");
                if (!saved) execute("ROLLBACK");
                removeStream(s, saved ? NULL : "disk");
            } else if (transient && !s->single) deferStream(s, r);
            else if (status != CURLE_OK || !completed(s, r, code))
                removeStream(s, code == 401 ? "login" : code == 403 ? "denied" :
                             code == 404 ? "missing" : code / 100 == 3 ? "redirect" : "response");
        }
        if (result != CURLM_OK) stop_public();
        for (PublicStream *s in streams) if (s->admitted) return 1;
        return streams.count ? 100 : 0;
    }
}

void stop_public(void) {
    for (PublicStream *s in [streams copy]) {
        if (s->single && !s->verifying && s->bytes > s->saved) checkpoint(s, false);
        removeStream(s, "restart");
    }
    if (multi) curl_multi_cleanup(multi);
    multi = NULL;
}

#include "controls.inc"

#include "oauth.inc"
#include "site.inc"
