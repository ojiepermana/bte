// Only a protected, flushed segment is excluded from a restarted transfer.
// Rebuild gaps from ordered receipts, never from the allocated file length.
static bool restoreGaps(PublicStream *s) {
    sqlite3_stmt *rows = NULL;
    if (sqlite3_prepare_v2(store, "SELECT start,length,sha256 FROM segments WHERE download=? ORDER BY start",
                           -1, &rows, NULL)) return false;
    sqlite3_bind_int64(rows, 1, s->identifier);
    Number last = 0, sum = 0;
    int rc;
    while ((rc = sqlite3_step(rows)) == SQLITE_ROW) {
        Number start = sqlite3_column_int64(rows, 0), length = sqlite3_column_int64(rows, 1);
        NSString *hash = field(rows, 2);
        if (!hash || start < last || start > s->total || length <= 0 || length > blockSize ||
            length > s->total - start || !matches(s->fd, start, length, hash.UTF8String)) break;
        gap(s, last, start);
        last = start + length;
        sum += length;
    }
    sqlite3_finalize(rows);
    gap(s, last, s->total);
    s->completeProbe = sum == s->total;
    return rc == SQLITE_DONE && sum == s->bytes;
}

static const char *control(Number id, NSDictionary *opts, NSDictionary *site) {
    NSString *action = opts[@"action"];
    if (!clean(action) || ![opts[@"version"] isKindOfClass:NSNumber.class]) return "invalid";
    sqlite3_stmt *row = query("SELECT d.state,d.reason,d.version,d.revision,d.validator,d.size,d.progress,"
        "d.name,d.device,d.inode,p.folder,p.device,p.inode,p.filename,p.owner,p.priority,p.digest,d.account "
        "FROM downloads d JOIN public_files p ON p.download=d.id WHERE d.id=? AND (d.account IS NULL OR EXISTS(SELECT 1 FROM dropbox_files WHERE download=d.id)) "
        "AND d.representation='identity' AND p.released=0 AND d.state!='done'", id);
    if (!row) return "missing";
    NSString *state = field(row, 0), *reason = field(row, 1), *source = field(row, 3);
    NSString *tag = field(row, 4), *part = field(row, 7), *folder = field(row, 10);
    NSString *name = field(row, 13), *owner = field(row, 14), *priority = field(row, 15), *digest = field(row, 16);
    Number version = sqlite3_column_int64(row, 2), total = sqlite3_column_int64(row, 5);
    Number progress = sqlite3_column_int64(row, 6), dev = sqlite3_column_int64(row, 8);
    ino_t ino = sqlite3_column_int64(row, 9), parent = sqlite3_column_int64(row, 12);
    Number account = sqlite3_column_int64(row, 17);
    Number volume = sqlite3_column_int64(row, 11);
    sqlite3_finalize(row);
    if ([reason isEqual:@"cancelled"] || !slot(part) || !slot(name) || !folder.isAbsolutePath) return "missing";
    if ([reason isEqual:@"discarding"] && ![action isEqual:@"discard"]) return "state";
    PublicStream *live = nil;
    for (PublicStream *s in streams) if (s->identifier == id) live = s;
    NSNumber *selected = opts[@"version"];
    Number observed = selected.longLongValue;
    if (CFGetTypeID((__bridge CFTypeRef)selected) == CFBooleanGetTypeID() ||
        ![selected isEqual:@(observed)] || observed > version ||
        (observed != version && (!live || observed < live->controlVersion ||
                                 ![@YES isEqual:opts[@"allowProgress"]]))) return "stale";
    if ([action isEqual:@"pause"]) {
        if (!live) return "state";
        if (live->single && !live->verifying && live->bytes > live->saved &&
            !checkpoint(live, false)) {
            removeStream(live, "disk");
            return "folder";
        }
        const char *error = change(PAUSE_JOB, id, NULL, 0);
        if (error) return error;
        if (!pausedSources) pausedSources = [NSMutableDictionary new];
        if (!account) pausedSources[@(id)] = live->url;
        removeStream(live, NULL);
        return NULL;
    }
    if ([action isEqual:@"first"] || [action isEqual:@"last"]) {
        bool first = [action isEqual:@"first"];
        if (!run("BEGIN IMMEDIATE; UPDATE public_files SET priority=%Q WHERE download=%lld;"
                 "UPDATE downloads SET version=version+1 WHERE id=%lld; COMMIT",
                 first ? "Tinggi" : "Rendah", id, id)) return "save-failed";
        if (live) {
            live->priority = first ? 1 : -1;
            markControl(live);
        }
        return NULL;
    }
    bool keep = [action isEqual:@"keep"], discard = [action isEqual:@"discard"];
    if (keep || discard) {
        if (live) removeStream(live, NULL);
        [pausedSources removeObjectForKey:@(id)];
        if (keep && live && live->single && !live->verifying && live->bytes > live->saved)
            checkpoint(live, false);
        if (!hold(id, discard ? "discarding" : "cancelled")) return "save-failed";
        if (discard) return discardWork(id, part, dev, ino, owner) ? NULL : "cleanup";
        return release_rights(id, owner) ? NULL : "save-failed";
    } else {
        bool resume = [action isEqual:@"resume"] && [state isEqual:@"paused"];
        bool retry = [action isEqual:@"retry"] && ([state isEqual:@"waiting"] || (site && [state isEqual:@"queued"]));
        if ((!resume && !retry) || live) return "state";
        if (account != [site[@"account"] longLongValue]) return "login-required";
        if (digest) {
            if (retry && ![reason isEqual:@"slot"]) return "fresh";
            bool occupied = false;
            if (!publish(id, NULL, &occupied)) return occupied ? "occupied" : "folder";
            [pausedSources removeObjectForKey:@(id)];
            return NULL;
        }
    }
    NSString *work = workPath(part), *final = [folder stringByAppendingPathComponent:name];
    PublicStream *s = [PublicStream new];
    s->identifier = id;
    s->fd = open(work.fileSystemRepresentation, O_RDWR | O_NONBLOCK | O_NOFOLLOW_ANY);
    struct stat file, dir;
    if (s->fd < 0 || fstat(s->fd, &file) || file.st_dev != dev || file.st_ino != ino ||
        !S_ISREG(file.st_mode) || file.st_nlink != 1 || file.st_uid != geteuid() || (file.st_mode & 077) ||
        lstat(folder.fileSystemRepresentation, &dir) || dir.st_dev != volume || dir.st_ino != parent ||
        !S_ISDIR(dir.st_mode) || access(folder.fileSystemRepresentation, W_OK | X_OK) ||
        !receipt(id, owner, public_rights(work, final, &file))) return "folder";
    bool supplied = opts[@"url"] && ![opts[@"url"] isEqual:@""];
    NSURL *url = site ? contentURL() : supplied ? public_url(opts[@"url"]) : pausedSources[@(id)];
    if (!url || (!site && ![source isEqual:opaque(url.absoluteString)])) return "fresh";
    if (supplied && [url.scheme isEqual:@"http"] && ![@YES isEqual:opts[@"http"]]) return "insecure";
    if (!prepare()) return "unavailable";
    if (site) {
        if (![source isEqual:site[@"rev"]] || total != [site[@"size"] longLongValue] ||
            file.st_size > total || (tag && ![tag isEqual:source])) return "fresh";
        bindSite(s, site);
        s->bytes = s->rate.measured = progress;
        if (!restoreGaps(s)) return "fresh";
    } else if (progress || tag) {
        if (!strong(tag) || total <= 0 || file.st_size > total) return "fresh";
        s->validator = tag;
        s->total = total;
        s->bytes = s->rate.measured = progress;
        s->rate.limit = 2;
        if (!restoreGaps(s)) return "fresh";
    } else if (file.st_size) return "fresh";
    if ([reason isEqual:@"exhausted"]) {
        sqlite3_stmt *retry = query("SELECT due FROM http_queue WHERE download=?", id);
        bool ready = retry && sqlite3_column_int64(retry, 0) <= utcMillis();
        sqlite3_finalize(retry);
        if (!ready) return "state";
        if (!run("UPDATE http_queue SET due=0 WHERE download=%lld", id)) return "save-failed";
    }
    if (!run("UPDATE downloads SET state='queued',reason=NULL,version=version+1 WHERE id=%lld", id))
        return "save-failed";
    [pausedSources removeObjectForKey:@(id)];
    activate(s, url, folder, work, dir, priority);
    return NULL;
}

const char *control_public(Number id, const void *payload, size_t size) {
    @autoreleasepool {
        NSData *data = [NSData dataWithBytes:payload length:size];
        NSDictionary *opts = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        if (![opts isKindOfClass:NSDictionary.class]) return "invalid";
        if (id) return control(id, opts, nil);
        return streams.count ? "state" : configure_queue(opts);
    }
}

// Legacy buttons use the same transition and validation as the batch panel.
const char *job_command(enum action command, Number id) {
    @autoreleasepool {
        sqlite3_stmt *row = query("SELECT version FROM downloads JOIN public_files ON download=id WHERE id=?", id);
        if (!row) return change(command, id, NULL, 0);
        Number version = sqlite3_column_int64(row, 0);
        sqlite3_finalize(row);
        return control(id, @{@"action":command == PAUSE_JOB ? @"pause" : @"resume", @"version":@(version)}, nil);
    }
}
