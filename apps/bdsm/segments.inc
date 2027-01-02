#include "rate.h"

// Only the worker loop touches these objects. A transfer owns the descriptor,
// each request owns its callback storage until curl is detached.
static const Number blockSize = 1024 * 1024;
@class Request;
@interface PublicStream : NSObject {
@public
    int fd;
    Number identifier, bytes, saved, timestamp, total, offset;
    DownloadRate rate;
    Usage usage;
    Number due, attempts, hostLimit, checkAfter;
    BOOL admitted;
    CC_SHA256_CTX hash, readback;
    NSString *publisher, *expected, *unregistered, *work, *folder, *validator;
    NSURL *url;
    NSDictionary *site;
    ContentHash content;
    BOOL verifying, single, fallback, completeProbe, idleFlush;
    struct stat original, parent;
    NSMutableArray<Request *> *active;
    NSMutableArray<NSValue *> *holes;
    NSInteger priority;
    Number slept, controlVersion;
}
@end
@implementation PublicStream
- (instancetype)init {
    if ((self = [super init])) {
        fd = -1;
        total = -1;
        rate.limit = 1;
        active = [NSMutableArray new];
        holes = [NSMutableArray new];
        CC_SHA256_Init(&hash);
    }
    return self;
}
- (void)dealloc {
    if (fd >= 0 && unregistered) {
        struct stat opened, path;
        if (!fstat(fd, &opened) && !lstat(unregistered.fileSystemRepresentation, &path) &&
            unchanged(&opened, &path) && !opened.st_size && opened.st_nlink == 1)
            unlink(unregistered.fileSystemRepresentation);
    }
    if (fd >= 0) close(fd);
}
@end

@interface Request : NSObject {
@public
    __weak PublicStream *job;
    CURL *easy;
    struct curl_slist *headers;
    Number start, end, paid, pausedUntil;
    BOOL limited, chargedRetry;
    NSMutableDictionary *fields;
    NSMutableData *body;
    NSString *digest;

}
@end
@implementation Request
- (void)dealloc {
    if (easy) curl_easy_cleanup(easy);
    curl_slist_free_all(headers);
}
@end

static void bindSite(PublicStream *s, NSDictionary *snapshot) {
    s->site = snapshot;
    s->total = [snapshot[@"size"] longLongValue];
    s->validator = snapshot[@"rev"];
    startHash(&s->content);
}

static CURLM *multi;
static NSMutableArray<PublicStream *> *streams;

static NSString *hexDigest(const unsigned char *digest) {
    char hex[65];
    for (int i = 0; i < 32; i++) snprintf(hex + i * 2, 3, "%02x", digest[i]);
    return [NSString stringWithUTF8String:hex];
}

static NSString *finishHash(CC_SHA256_CTX copy) {
    unsigned char bytes[32];
    CC_SHA256_Final(bytes, &copy);
    return hexDigest(bytes);
}

static Number now(void) { return clock_gettime_nsec_np(CLOCK_MONOTONIC) / 1000000; }
static Number sleepTime(void) {
    Number elapsed = now() - (Number)(clock_gettime_nsec_np(CLOCK_UPTIME_RAW) / 1000000);
    return elapsed + (testing && !access("simulate-sleep", F_OK) ? 1000 : 0);
}

static bool writable(PublicStream *s) {
    struct stat file, path, dir;
    return !(testing && getenv("BDSM_TEST_FULL")) && sleepTime() - s->slept < 100 &&
        !fstat(s->fd, &file) && S_ISREG(file.st_mode) && file.st_uid == geteuid() &&
        file.st_nlink == 1 && !(file.st_mode & 077) && (file.st_mode & S_IWUSR) &&
        !lstat(s->work.fileSystemRepresentation, &path) && unchanged(&file, &path) &&
        !lstat(s->folder.fileSystemRepresentation, &dir) && S_ISDIR(dir.st_mode) &&
        dir.st_dev == s->parent.st_dev && dir.st_ino == s->parent.st_ino &&
        !access(s->folder.fileSystemRepresentation, W_OK | X_OK);
}

static bool checkpoint(PublicStream *s, bool complete) {
    Number id = s->identifier, length = s->bytes;
    NSString *digest = finishHash(s->hash);
    if (!writable(s) || fsync(s->fd)) return false;
    if (complete) {
        if ((s->total >= 0 && length != s->total) || (s->publisher && ![s->publisher isEqual:digest])) return false;
        s->expected = digest;
        char origin[128];
        snprintf(origin, sizeof origin, "0081;%lx;BDSM;", (unsigned long)time(NULL));
        if (fsetxattr(s->fd, "com.apple.quarantine", origin, strlen(origin), 0, 0) && errno != ENOTSUP)
            return false;
        if (fsync(s->fd)) return false;
    }
    bool ok = execute("BEGIN IMMEDIATE") &&
        (!complete || run("DELETE FROM segments WHERE download=%lld", id)) &&
        (!length || run("INSERT OR REPLACE INTO segments VALUES(%lld,0,%lld,%Q)", id, length, digest.UTF8String)) &&
        run("UPDATE downloads SET length=%lld,progress=%lld,size=nullif(%lld,-1),version=version+1 WHERE id=%lld",
            length, length, complete ? length : s->total, id) &&
        (!complete || run("UPDATE public_files SET digest=%Q,publisher=%Q WHERE download=%lld",
                          digest.UTF8String, s->publisher.UTF8String, id)) && execute("COMMIT");
    if (!ok) execute("ROLLBACK");
    s->saved = length;
    s->timestamp = now();
    return ok;
}

static bool parseLength(NSString *value, Number *result) {
    const char *p = value.UTF8String;
    if (!p || !*p || strspn(p, "0123456789") != strlen(p)) return false;
    errno = 0;
    *result = strtoll(p, NULL, 10);
    return !errno;
}

static bool strong(NSString *tag) {
    if (tag.length < 2 || tag.length > 1024 || ![tag hasPrefix:@"\""] || ![tag hasSuffix:@"\""]) return false;
    for (NSUInteger i = 1; i + 1 < tag.length; i++) {
        unichar c = [tag characterAtIndex:i];
        if (c < 33 || c == 34 || c > 126) return false;
    }
    return true;
}

static size_t header(char *data, size_t unit, size_t count, void *context) {
    Request *r = (__bridge Request *)context;
    size_t n = unit * count;
    NSString *line = [[NSString alloc] initWithBytes:data length:n encoding:NSISOLatin1StringEncoding];
    if ([line hasPrefix:@"HTTP/"]) {
        long status = 0;
        curl_easy_getinfo(r->easy, CURLINFO_RESPONSE_CODE, &status);
        r->limited = status == 429 || status == 503;
        [r->fields removeAllObjects];
        r->digest = nil;
        return n;
    }
    NSRange colon = [line rangeOfString:@":"];
    if (colon.location == NSNotFound) return [line hasPrefix:@" "] || [line hasPrefix:@"\t"] ? 0 : n;
    NSString *key = [line substringToIndex:colon.location].lowercaseString;
    NSString *value = [[line substringFromIndex:colon.location + 1]
                       stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (r->limited) {
        if ([key isEqual:@"retry-after"]) {
            if (!clean(value) || r->fields[key]) r->fields[key] = @"99999999999999999999";
            else r->fields[key] = value;
        }
        return n;
    }
    if (!clean(value)) return 0;
    if ([@[@"content-range",@"content-length",@"content-encoding",@"content-type",@"etag",@"dropbox-api-result"] containsObject:key]) {
        if (r->fields[key]) return 0;
        r->fields[key] = value;
    }
    if (([key isEqual:@"content-encoding"] && ![value.lowercaseString isEqual:@"identity"]) ||
        ([key isEqual:@"content-type"] && ([value.lowercaseString containsString:@"html"] ||
                                            [value.lowercaseString containsString:@"multipart/"]))) return 0;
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
            if (r->digest && ![r->digest isEqual:hex]) return 0;
            r->digest = hex;
            found = YES;
        }
        if (!found) return 0;
    }
    return n;
}

static bool loginPage(NSData *prefix) {
    const unsigned char *p = prefix.bytes;
    size_t left = MIN(prefix.length, 4096);
    if (left >= 3 && !memcmp(p, "\xef\xbb\xbf", 3)) { p += 3; left -= 3; }
    // The 200 path presents a cumulative prefix, possibly ending inside a
    // comment. Reparse it on the next callback without scanning binary data.
    for (;;) {
        while (left && *p && strchr(" \r\n\t\f", *p)) { p++; left--; }
        bool comment = left >= 4 && !memcmp(p, "<!--", 4);
        bool xml = left >= 5 && !strncasecmp((const char *)p, "<?xml", 5);
        if (!comment && !xml) break;
        size_t open = comment ? 4 : 5, close = comment ? 3 : 2;
        const unsigned char *end = memmem(p + open, left - open, comment ? "-->" : "?>", close);
        if (!end) return prefix.length >= 4096;
        left -= (size_t)(end - p) + close;
        p = end + close;
    }
    const char *tags[] = {"<html", "<!doctype html", "<form", "<head", "<body", "<input",
                          "<title", "<meta", "<script", "<div", "<main"};
    for (size_t i = 0; i < sizeof tags / sizeof *tags; i++) {
        size_t n = strlen(tags[i]);
        if (left > n && !strncasecmp((const char *)p, tags[i], n) &&
            p[n] && strchr(" >/\r\n\t\f", p[n])) return true;
    }
    return false;
}

static size_t receive_bytes(char *data, size_t unit, size_t count, void *context) {
    Request *r = (__bridge Request *)context;
    PublicStream *s = r->job;
    size_t n = unit * count;
    long code = 0;
    curl_easy_getinfo(r->easy, CURLINFO_RESPONSE_CODE, &code);
    if (code == 200 || code == 206) {
        Number second = now() / 1000;
        r->paid += charge(&s->usage, Download, (Number)n - r->paid, second);
        if (r->paid < (Number)n) {
            r->pausedUntil = second + 1;
            return CURL_WRITEFUNC_PAUSE;
        }
        r->paid = 0;
    }
    if (code == 206) {
        if (n > r->end - r->start - (Number)r->body.length) return 0;
        [r->body appendBytes:data length:n];
        return n;
    }
    if (code == 416) return n;
    if (code != 200 || s->validator || r->fields[@"content-range"] || !writable(s)) return 0;
    if (r->fields[@"content-length"] && !parseLength(r->fields[@"content-length"], &s->total)) return 0;
    s->single = YES;
    if (r->body.length < 4096) {
        [r->body appendBytes:data length:MIN(n, 4096 - r->body.length)];
        if (loginPage(r->body)) return 0;
    }
    if (write(s->fd, data, n) != (ssize_t)n) return 0;
    s->bytes += n;
    CC_SHA256_Update(&s->hash, data, (CC_LONG)n);
    if ((s->idleFlush || s->bytes - s->saved >= 16777216 || now() - s->timestamp >= 2000) &&
        !checkpoint(s, false)) return 0;
    s->idleFlush = NO;
    return n;
}

static bool launch(PublicStream *s, Number start, Number end, bool retryBatch) {
    Request *r = [Request new];
    r->job = s;
    r->chargedRetry = retryBatch;
    r->start = start;
    r->end = end;
    r->body = [NSMutableData new];
    r->fields = [NSMutableDictionary new];
    CURL *easy = r->easy = curl_easy_init();
    if (!easy) return false;
    if (s->site) {
        NSString *arg = [NSString stringWithFormat:@"Dropbox-API-Arg: {\"path\":\"%@\"}", s->site[@"id"]];
        if (!addHeader(&r->headers, [@"Authorization: Bearer " stringByAppendingString:s->site[@"token"]]) ||
            !addHeader(&r->headers, arg) || !addHeader(&r->headers, @"Content-Type:") ||
            !addHeader(&r->headers, [NSString stringWithFormat:@"Range: bytes=%lld-%lld", start, end - 1]) ||
            curl_easy_setopt(easy, CURLOPT_POSTFIELDS, "") ||
            curl_easy_setopt(easy, CURLOPT_HTTPHEADER, r->headers)) return false;
    } else if (s->validator) {
        NSString *line = [@"If-Range: " stringByAppendingString:s->validator];
        r->headers = curl_slist_append(NULL, line.UTF8String);
        if (!r->headers || curl_easy_setopt(easy, CURLOPT_HTTPHEADER, r->headers)) return false;
    }
    NSString *range = start == end ? [NSString stringWithFormat:@"%lld-", start] :
        [NSString stringWithFormat:@"%lld-%lld", start, end - 1];
    if ((!s->site && !s->fallback && curl_easy_setopt(easy, CURLOPT_RANGE, range.UTF8String)) ||
        curl_easy_setopt(easy, CURLOPT_URL, s->url.absoluteString.UTF8String) ||
        curl_easy_setopt(easy, CURLOPT_ACCEPT_ENCODING, "identity") ||
        curl_easy_setopt(easy, CURLOPT_HTTP_CONTENT_DECODING, 0L) ||
        curl_easy_setopt(easy, CURLOPT_DISALLOW_USERNAME_IN_URL, 1L) ||
        curl_easy_setopt(easy, CURLOPT_PROXY, "") ||
        curl_easy_setopt(easy, CURLOPT_CONNECTTIMEOUT, 15L) ||
        curl_easy_setopt(easy, CURLOPT_LOW_SPEED_LIMIT, 1L) ||
        curl_easy_setopt(easy, CURLOPT_LOW_SPEED_TIME, testing && getenv("BDSM_TEST_TIMEOUT") ? 1L : 60L) ||
        curl_easy_setopt(easy, CURLOPT_WRITEFUNCTION, receive_bytes) ||
        curl_easy_setopt(easy, CURLOPT_WRITEDATA, (__bridge void *)r) ||
        curl_easy_setopt(easy, CURLOPT_HEADERFUNCTION, header) ||
        curl_easy_setopt(easy, CURLOPT_HEADERDATA, (__bridge void *)r) ||
        curl_easy_setopt(easy, CURLOPT_PRIVATE, (__bridge void *)r) ||
        curl_multi_add_handle(multi, easy)) return false;
    [s->active addObject:r];
    return true;
}

static void gap(PublicStream *s, Number start, Number end) {
    if (end > start) [s->holes addObject:[NSValue valueWithRange:NSMakeRange(start, end - start)]];
}

static bool acceptRange(PublicStream *s, Request *r) {
    NSString *tag = r->fields[@"etag"], *range = r->fields[@"content-range"];
    Number total, length;
    if (s->site) {
        NSData *data = [r->fields[@"dropbox-api-result"] dataUsingEncoding:NSISOLatin1StringEncoding];
        if (!fileMatches(s->site, jsonObject(data))) return false;
        tag = s->validator;
    }
    if (s->fallback || !parseLength([range componentsSeparatedByString:@"/"].lastObject, &total) ||
        total <= r->start || !parseLength(r->fields[@"content-length"], &length) ||
        length != MIN(total, r->end) - r->start || length != (Number)r->body.length ||
        ![range isEqual:[NSString stringWithFormat:@"bytes %lld-%lld/%lld", r->start,
                        r->start + length - 1, total]] || (!s->site && loginPage(r->body))) return false;
    unsigned char hash[32];
    CC_SHA256(r->body.bytes, (CC_LONG)length, hash);
    NSString *digest = hexDigest(hash);
    if (r->digest && ![digest isEqual:r->digest]) return false;
    if (!s->validator) {
        if (!strong(tag)) { s->fallback = YES; return true; }
        s->validator = tag;
        s->total = total;
        s->rate.limit = 2;
        s->rate.sample = now();
        s->rate.measured = length;
        gap(s, length, total);
    }
    if (![tag isEqual:s->validator] || total != s->total || !writable(s) ||
        pwrite(s->fd, r->body.bytes, length, r->start) != length || fsync(s->fd)) return false;
    test_stop("flushed");
    Number id = s->identifier;
    if (!execute("BEGIN IMMEDIATE") ||
        !run("INSERT INTO segments VALUES(%lld,%lld,%lld,%Q)", id, r->start, length, digest.UTF8String) ||
        !run("UPDATE downloads SET validator=%Q,size=%lld,length=max(length,%lld),progress=progress+%lld,"
             "version=version+1 WHERE id=%lld", tag.UTF8String, total, r->start + length, length, id) ||
        !execute("COMMIT")) {
        execute("ROLLBACK");
        return false;
    }
    s->bytes += length;
    test_stop("segment");
    return true;
}

// Pause and manual retry replace the stream, but the file keeps its debit.
// Keep only detached IDs for this second, off the receive callback path.
static NSMutableDictionary<NSNumber *, NSValue *> *detached;
static Number detachedSecond;

static void removeStream(PublicStream *s, const char *reason) {
    Number second = now() / 1000;
    if (second != detachedSecond) {
        detached = [NSMutableDictionary new];
        detachedSecond = second;
    }
    if (s->usage.second == second && s->usage.incoming)
        detached[@(s->identifier)] = [NSValue valueWithBytes:&s->usage objCType:@encode(Usage)];
    for (Request *r in s->active) curl_multi_remove_handle(multi, r->easy);
    [s->active removeAllObjects];
    [streams removeObject:s];
    if (reason) hold(s->identifier, reason);
}

static bool networkReady(PublicStream *s);
static Number utcMillis(void);

static Number connectionsLeft(PublicStream *s) {
    Number global = 16, host = s->hostLimit;
    for (PublicStream *other in streams) {
        global -= (Number)other->active.count;
        if ([other->url.host isEqual:s->url.host]) host -= (Number)other->active.count;
    }
    return MIN(global, host);
}

static void schedule(PublicStream *s) {
    if (!s->admitted || s->verifying) return;
    if (s->site && s->completeProbe) {
        if (fstat(s->fd, &s->original)) { removeStream(s, "disk"); return; }
        CC_SHA256_Init(&s->readback);
        s->verifying = YES;
        return;
    }
    for (Request *r in s->active) {
        if (r->pausedUntil && now() / 1000 >= r->pausedUntil) {
            r->pausedUntil = 0;
            if (curl_easy_pause(r->easy, CURLPAUSE_CONT) != CURLE_OK) {
                removeStream(s, "response");
                return;
            }
        }
    }
    if (s->validator) measure_rate(&s->rate, now(), s->bytes);
    Number slots = connectionsLeft(s);
    if (s->due && (!networkReady(s) || s->due > utcMillis() || slots <= 0)) {
        if (!run("UPDATE downloads SET state='queued',reason='backoff',version=version+1 WHERE id=%lld",
                 s->identifier)) { removeStream(s, "disk"); return; }
        s->admitted = NO;
        s->checkAfter = now() + 1000;
        return;
    }
    // The first wave shares one debit even when resume restored parallel ranges.
    bool retryBatch = s->due != 0;
    while (slots > 0 && (Number)s->active.count < s->rate.limit) {
        Number start = 0, end = blockSize;
        if (s->completeProbe) {
            start = end = s->total;
            s->completeProbe = NO;
        } else if (s->validator) {
            NSValue *largest = nil;
            for (NSValue *v in s->holes)
                if (!largest || v.rangeValue.length > largest.rangeValue.length) largest = v;
            if (!largest) return;
            NSRange hole = largest.rangeValue;
            [s->holes removeObject:largest];
            start = hole.location;
            end = start + MIN(blockSize, (Number)hole.length);
            gap(s, end, NSMaxRange(hole));
        }
        if (!launch(s, start, end, retryBatch)) { removeStream(s, "network"); return; }
        if (s->due) {
            if (!run("UPDATE http_queue SET attempts=attempts+1,due=0 WHERE download=%lld", s->identifier)) {
                removeStream(s, "disk");
                return;
            }
            s->attempts++;
            s->due = 0;
        }
        slots--;
    }
}

// Read one receipt per turn so cancellation can interrupt verification.
// Only after checking every segment do we collapse them to the 0002 proof.
static bool verify_step(PublicStream *s) {
    unsigned char buffer[1024 * 1024];
    Number remaining = s->bytes - s->offset;
    if (remaining) {
        Number count;
        NSString *expected = nil;
        if (s->validator) {
            sqlite3_stmt *row = lookup("SELECT start,length,sha256 FROM segments WHERE download=? "
                                      "AND start>=?2 ORDER BY start LIMIT 1", s->identifier, s->offset);
            if (!row) return false;
            count = sqlite3_column_int64(row, 1);
            expected = field(row, 2);
            bool valid = sqlite3_column_int64(row, 0) == s->offset && expected &&
                         count > 0 && count <= blockSize && count <= remaining;
            sqlite3_finalize(row);
            if (!valid) return false;
        } else count = MIN(remaining, testing && getenv("BDSM_TEST_SLOW_VERIFY") ? 4096 : blockSize);
        if (pread(s->fd, buffer, count, s->offset) != count) return false;
        if (expected) {
            unsigned char hash[32];
            CC_SHA256(buffer, (CC_LONG)count, hash);
            if (![expected isEqual:hexDigest(hash)]) return false;
        }
        if (s->site) appendHash(&s->content, buffer, (unsigned)count);
        CC_SHA256_Update(&s->readback, buffer, (CC_LONG)count);
        s->offset += count;
        if (s->offset < s->bytes) return true;
    }
    struct stat file;
    if (fstat(s->fd, &file) || !unchanged(&file, &s->original) || file.st_size != s->bytes) return false;
    if (s->validator) {
        if (s->site) {
            if (s->content.used) endBlock(&s->content);
            if (![finishHash(s->content.joined) isEqual:s->site[@"content_hash"]]) return false;
        }
        s->hash = s->readback;
        if (!checkpoint(s, true) || fstat(s->fd, &s->original)) return false;
        test_stop("verified");
    }
    if (![s->expected isEqual:finishHash(s->readback)]) return false;
    if (!publish(s->identifier, &s->original, NULL)) hold(s->identifier, "slot");
    [streams removeObject:s];
    return true;
}

static bool prepare(void) {
    if (!multi) {
        multi = curl_multi_init();
        streams = [NSMutableArray new];
    }
    return multi != NULL;
}

// Progress events still get distinct journal versions. A command invalidates
// every selection made before it, even if the state later looks identical.
static void markControl(PublicStream *s) {
    sqlite3_stmt *row = query("SELECT version FROM downloads WHERE id=?", s->identifier);
    s->controlVersion = row ? sqlite3_column_int64(row, 0) : LLONG_MAX;
    sqlite3_finalize(row);
}

#include "admission.inc"

static void activate(PublicStream *s, NSURL *url, NSString *folder, NSString *work,
                     struct stat parent, NSString *priority) {
    NSNumber *key = @(s->identifier);
    if (detachedSecond == now() / 1000)
        [detached[key] getValue:&s->usage size:sizeof(Usage)];
    [detached removeObjectForKey:key];
    s->url = url;
    s->folder = folder;
    s->work = work;
    s->parent = parent;
    s->priority = [priority isEqual:@"Tinggi"] ? 1 : [priority isEqual:@"Rendah"] ? -1 : 0;
    s->timestamp = s->rate.sample = now();
    s->slept = sleepTime();
    markControl(s);
    sqlite3_stmt *row = query("SELECT attempts,due FROM http_queue WHERE download=?", s->identifier);
    if (!row) { hold(s->identifier, "disk"); return; }
    s->attempts = sqlite3_column_int64(row, 0);
    s->due = sqlite3_column_int64(row, 1);
    sqlite3_finalize(row);
    char sql[192];
    snprintf(sql, sizeof sql, "SELECT coalesce((SELECT slots FROM host_limits WHERE host='%s'),8)",
             opaque(url.host).UTF8String);
    s->hostLimit = scalar(sql);
    if (s->hostLimit < 1) { hold(s->identifier, "disk"); return; }
    [streams addObject:s];
    admit();
}
