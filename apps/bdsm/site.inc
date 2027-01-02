extern NSString *refreshSecret(Number account);

// Exactly one operation for each account. Background threads receive only
// immutable inputs. Only the worker applies completions or touches SQLite.
@interface SiteOperation : NSObject
@property (atomic) BOOL cancelled;
@property (atomic, copy) NSDictionary *result;
@property (nonatomic, copy) NSDictionary *request;
@property (nonatomic, copy) NSString *ticket;
@end
@implementation SiteOperation
@end

static NSMutableDictionary<NSNumber *, SiteOperation *> *pendingSite;
static NSMutableDictionary *sessions, *pages, *answers;

// A late 401 from an older stream must not invalidate a new login.
static void expiredAccess(NSDictionary *snapshot) {
    NSNumber *key = snapshot[@"account"];
    if ([sessions[key][@"generation"] isEqual:snapshot[@"generation"]])
        [sessions removeObjectForKey:key];
}

static NSDictionary *failure(NSString *reason) { return @{@"error":reason}; }

static NSString *providerID(Number account) {
    sqlite3_stmt *row = query("SELECT provider_id FROM dropbox_accounts b JOIN accounts a ON a.id=b.account "
        "JOIN sites s ON s.id=a.site WHERE a.id=? AND s.mode='dropbox' AND s.domain='dropbox.com'", account);
    NSString *identity = row ? field(row, 0) : nil;
    sqlite3_finalize(row);
    return identity;
}

static BOOL validEntry(NSDictionary *entry) {
    if (![entry isKindOfClass:NSDictionary.class] || !slot(entry[@"name"])) return NO;
    NSString *key = entry[@"id"];
    if (!clean(key) || ![key hasPrefix:@"id:"] || key.length <= 3 ||
        [key rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:
            @"0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz_-:"].invertedSet].location != NSNotFound)
        return NO;
    if ([entry[@".tag"] isEqual:@"folder"]) return YES;
    NSString *hash = entry[@"content_hash"];
    NSNumber *size = entry[@"size"];
    return [entry[@".tag"] isEqual:@"file"] && ![entry[@"is_downloadable"] isEqual:@NO] &&
        clean(entry[@"rev"]) && [entry[@"rev"] length] && clean(hash) && hash.length == 64 &&
        strspn(hash.UTF8String, "0123456789abcdef") == 64 && [size isKindOfClass:NSNumber.class] &&
        size.longLongValue >= 0 && [size isEqual:@(size.longLongValue)];
}

static NSArray *waitingFiles(Number account, BOOL paused) {
    // Detach before taking versions. A free slot during metadata checks
    // must never admit a queued stream with the old snapshot.
    for (PublicStream *s in [streams copy])
        if (!s->admitted && [s->site[@"account"] longLongValue] == account) removeStream(s, "login");
    NSMutableArray *files = [NSMutableArray new];
    Number last = 0;
    while (true) {
        sqlite3_stmt *row = lookup("SELECT d.id,d.version,d.state,d.revision,d.size,p.filename,f.file_id,f.content_hash "
            "FROM downloads d JOIN public_files p ON p.download=d.id JOIN dropbox_files f ON f.download=d.id "
            "WHERE d.account=? AND d.id>?2 AND p.released=0 AND d.representation='identity' "
            "AND d.state IN ('waiting','paused','queued') AND coalesce(d.reason,'') NOT IN "
            "('cancelled','discarding','registering') ORDER BY d.id LIMIT 1", account, last);
        if (!row) break;
        last = sqlite3_column_int64(row, 0);
        NSString *state = field(row, 2);
        NSDictionary *item = @{@"job":@(last), @"version":@(sqlite3_column_int64(row, 1)),
            @"state":state, @"rev":field(row, 3), @"size":@(sqlite3_column_int64(row, 4)),
            @"name":field(row, 5), @"id":field(row, 6), @"content_hash":field(row, 7), @".tag":@"file"};
        sqlite3_finalize(row);
        if ((paused || ![state isEqual:@"paused"]) && validEntry(item)) [files addObject:item];
    }
    return files;
}

static NSDictionary *performSite(SiteOperation *operation, NSDictionary *auth, NSString *secret) {
    NSDictionary *request = operation.request;
    if (operation.cancelled) return nil;
    NSString *action = request[@"action"];
    BOOL login = [action isEqual:@"login"];
    if (login || !auth || [auth[@"expires"] longLongValue] <= now() + 15000) {
        auth = login || secret ? authorize(login ? nil : secret) : nil;
        if (auth[@"invalidGrant"]) return failure(@"invalid_grant");
        if (!auth) return failure(@"login");
    }
    if (operation.cancelled) return nil;
    if (request[@"provider"] && ![request[@"provider"] isEqual:auth[@"provider"]]) return failure(@"account");
    NSString *token = auth[@"token"];
    if ([action isEqual:@"revoke"]) {
        NSDictionary *reply = rpc(@"/2/auth/token/revoke", token, nil);
        return reply && !reply[@"unauthorized"] ? @{@"revoked":@YES} : failure(@"revoke");
    }
    if ([action isEqual:@"list"]) {
        NSString *cursor = request[@"cursor"];
        NSDictionary *reply = cursor ?
            rpc(@"/2/files/list_folder/continue", token, @{@"cursor":cursor}) :
            rpc(@"/2/files/list_folder", token, @{@"path":request[@"path"] ?: @"", @"limit":@25});
        if (reply[@"unauthorized"]) return failure(@"login");
        if (![reply[@"entries"] isKindOfClass:NSArray.class] ||
            ![reply[@"has_more"] isKindOfClass:NSNumber.class] ||
            ([reply[@"has_more"] boolValue] && !clean(reply[@"cursor"]))) return failure(@"listing");
        NSMutableArray *entries = [NSMutableArray new];
        for (NSDictionary *item in reply[@"entries"]) if (validEntry(item)) [entries addObject:item];
        return @{@"auth":auth, @"entries":entries, @"cursor":[reply[@"has_more"] boolValue] ? reply[@"cursor"] : @""};
    }
    NSMutableArray *checks = [NSMutableArray new];
    for (NSDictionary *item in request[@"files"]) {
        if (operation.cancelled) return nil;
        NSDictionary *meta = rpc(@"/2/files/get_metadata", token, @{@"path":item[@"id"]});
        if (meta[@"unauthorized"]) return failure(@"login");
        if (meta[@"denied"]) [checks addObject:@"denied"];
        else if (!meta) [checks addObject:@"unavailable"];
        else [checks addObject:fileMatches(item, meta) ? @"matched" : @"changed"];
    }
    return @{@"auth":auth, @"checks":checks};
}

static Number addIdentity(NSString *provider, NSString *alias) {
    if (!execute("BEGIN IMMEDIATE")) return 0;
    bool ok = execute("INSERT INTO sites(domain,alias,mode,capabilities) SELECT 'dropbox.com','Dropbox','dropbox',1 "
                      "WHERE NOT EXISTS(SELECT 1 FROM sites WHERE domain='dropbox.com' AND mode='dropbox')") &&
        run("INSERT INTO accounts(site,alias) SELECT id,%Q FROM sites WHERE domain='dropbox.com' "
            "AND mode='dropbox' ORDER BY id LIMIT 1", alias.UTF8String);
    Number account = sqlite3_last_insert_rowid(store);
    if (ok && run("INSERT INTO dropbox_accounts VALUES(%lld,%Q)", account, provider.UTF8String) &&
        execute("COMMIT")) return account;
    execute("ROLLBACK");
    return 0;
}

static BOOL disconnectSite(NSNumber *key) {
    for (PublicStream *s in [streams copy])
        if ([s->site[@"account"] isEqual:key]) removeStream(s, "login");
    [sessions removeObjectForKey:key];
    [pages removeObjectForKey:key];
    return !account_action(DISCONNECT, key.longLongValue, NULL, 0);
}

static NSDictionary *applySite(NSNumber *key, NSDictionary *request, NSDictionary *reply) {
    if ([reply[@"error"] isEqual:@"invalid_grant"])
        return failure(disconnectSite(key) ? @"login" : @"cleanup");
    if (reply[@"error"] || reply[@"revoked"]) {
        if ([reply[@"error"] isEqual:@"login"]) [sessions removeObjectForKey:key];
        return reply;
    }
    NSDictionary *auth = reply[@"auth"];
    if (!key.longLongValue) {
        key = @(addIdentity(auth[@"provider"], request[@"alias"]));
        if (!key.longLongValue) return failure(@"duplicate");
    }
    if (![providerID(key.longLongValue) isEqual:auth[@"provider"]]) return failure(@"account");
    if ([request[@"action"] isEqual:@"login"]) {
        NSData *data = [auth[@"refresh"] dataUsingEncoding:NSUTF8StringEncoding];
        if (account_action(SAVE, key.longLongValue, data.bytes, data.length)) return failure(@"save");
        [pages removeObjectForKey:key];
    }
    NSString *generation = auth[@"generation"] ?: NSUUID.UUID.UUIDString;
    sessions[key] = @{@"generation":generation, @"token":auth[@"token"], @"provider":auth[@"provider"], @"expires":auth[@"expires"]};
    if (reply[@"entries"]) {
        NSString *page = NSUUID.UUID.UUIDString;
        pages[key] = @{@"entries":reply[@"entries"], @"cursor":reply[@"cursor"], @"page":page};
        NSMutableArray *display = [NSMutableArray new];
        for (NSDictionary *entry in reply[@"entries"])
            [display addObject:@{@"name":entry[@"name"], @"folder":@([entry[@".tag"] isEqual:@"folder"])}];
        return @{@"entries":display, @"page":page, @"more":@([reply[@"cursor"] length] > 0)};
    }
    NSMutableArray *results = [NSMutableArray new];
    NSUInteger index = 0;
    for (NSDictionary *file in request[@"files"]) {
        Number job = [file[@"job"] longLongValue];
        const char *error = NULL;
        NSMutableDictionary *snapshot = [file mutableCopy];
        snapshot[@"account"] = key;
        snapshot[@"generation"] = generation;
        snapshot[@"token"] = auth[@"token"];
        NSString *check = reply[@"checks"][index++];
        if (![check isEqual:@"matched"]) {
            error = check.UTF8String;
            if (job) run("UPDATE downloads SET state='waiting',reason=%Q,version=version+1 "
                         "WHERE id=%lld AND version=%lld AND state!='paused'", error, job, [file[@"version"] longLongValue]);
        } else if (job) {
            NSString *action = [file[@"state"] isEqual:@"paused"] ? @"resume" : @"retry";
            error = control(job, @{@"action":action, @"version":file[@"version"]}, snapshot);
        } else {
            error = begin(@{@"name":file[@"name"], @"folder":request[@"folder"],
                            @"category":@"Dropbox", @"tag":@"", @"priority":@"Normal"}, &job, snapshot);
        }
        [results addObject:@{@"job":@(job), @"status":error ? @(error) : @"started"}];
    }
    return @{@"account":key, @"jobs":results};
}

bool pump_site(void) {
    @autoreleasepool {
        for (NSNumber *key in pendingSite.allKeys) {
            SiteOperation *operation = pendingSite[key];
            NSDictionary *reply = operation.result;
            if (!reply) continue;
            if (answers.count >= 64) [answers removeObjectForKey:answers.allKeys.firstObject];
            answers[operation.ticket] = applySite(key, operation.request, reply);
            [pendingSite removeObjectForKey:key];
        }
        return pendingSite.count != 0;
    }
}

static NSDictionary *siteRequest(NSDictionary *input) {
    if (!pendingSite) {
        pendingSite = [NSMutableDictionary new];
        sessions = [NSMutableDictionary new];
        pages = [NSMutableDictionary new];
        answers = [NSMutableDictionary new];
    }
    NSString *action = input[@"action"];
    if ([action isEqual:@"poll"] && clean(input[@"ticket"])) {
        NSString *ticket = input[@"ticket"];
        for (SiteOperation *op in pendingSite.allValues)
            if ([op.ticket isEqual:ticket]) return @{@"pending":@YES};
        return answers[ticket] ?: failure(@"expired");
    }
    if ([action isEqual:@"accounts"]) {
        NSMutableArray *items = [NSMutableArray new];
        Number last = 0;
        while (true) {
            sqlite3_stmt *row = query("SELECT a.id,a.alias FROM accounts a JOIN dropbox_accounts b "
                                      "ON b.account=a.id WHERE a.id>? ORDER BY a.id LIMIT 1", last);
            if (!row) break;
            last = sqlite3_column_int64(row, 0);
            [items addObject:@{@"account":@(last), @"alias":field(row, 1), @"access":@(key_available(last)),
                                @"busy":@(pendingSite[@(last)] != nil)}];
            sqlite3_finalize(row);
        }
        return @{@"accounts":items, @"configured":@(appKey() != nil)};
    }
    if (!appKey() && ![action isEqual:@"disconnect"] && ![action isEqual:@"revoke"]) return failure(@"configuration");
    NSNumber *key = input[@"account"] ?: @0;
    if (![key isKindOfClass:NSNumber.class] || key.longLongValue < 0 ||
        ![key isEqual:@(key.longLongValue)]) return failure(@"invalid");
    Number account = key.longLongValue;
    NSString *provider = providerID(account);
    if ((account && !provider) || (!account && ![action isEqual:@"login"])) return failure(@"account");
    NSMutableDictionary *request = [NSMutableDictionary dictionary];
    if (provider) request[@"provider"] = provider;
    NSDictionary *auth = sessions[key];
    NSString *secret = [action isEqual:@"disconnect"] || [action isEqual:@"login"] ? nil : refreshSecret(account);
    if ([action isEqual:@"disconnect"] || [action isEqual:@"revoke"]) {
        pendingSite[key].cancelled = YES;
        [pendingSite removeObjectForKey:key];
        if (!disconnectSite(key)) return failure(@"cleanup");
        if ([action isEqual:@"disconnect"]) return @{@"disconnected":@YES};
    } else if (pendingSite[key]) {
        SiteOperation *other = pendingSite[key];
        if ([action isEqual:@"login"] && [other.request[@"action"] isEqual:action])
            return @{@"ticket":other.ticket};
        return failure(@"busy");
    } else if ([action isEqual:@"login"] || [action isEqual:@"resume"]) {
        if (!account) {
            if (!clean(input[@"alias"]) || ![input[@"alias"] length] || [input[@"alias"] length] > 64)
                return failure(@"alias");
            request[@"alias"] = input[@"alias"];
        }
        request[@"files"] = account ? waitingFiles(account, [action isEqual:@"resume"]) : @[];
    } else if ([action isEqual:@"list"] || [action isEqual:@"get"]) {
        NSDictionary *page = pages[key];
        if (input[@"page"] && ![page[@"page"] isEqual:input[@"page"]]) return failure(@"stale");
        if ([action isEqual:@"get"] || input[@"index"]) {
            if (!input[@"page"]) return failure(@"stale");
            NSArray *indices = input[@"index"] ? @[input[@"index"]] : input[@"indices"];
            if (![indices isKindOfClass:NSArray.class] || !indices.count || indices.count > 100) return failure(@"selection");
            NSMutableArray *files = [NSMutableArray new];
            for (NSNumber *number in indices) {
                if (![number isKindOfClass:NSNumber.class] || number.unsignedIntegerValue >= [page[@"entries"] count])
                    return failure(@"selection");
                NSDictionary *entry = page[@"entries"][number.unsignedIntegerValue];
                if ([action isEqual:@"list"] && [entry[@".tag"] isEqual:@"folder"]) request[@"path"] = entry[@"id"];
                else if ([action isEqual:@"get"] && [entry[@".tag"] isEqual:@"file"]) [files addObject:entry];
                else return failure(@"selection");
            }
            if (files.count) {
                if (!clean(input[@"folder"]) || ![input[@"folder"] isAbsolutePath]) return failure(@"folder");
                request[@"folder"] = input[@"folder"];
                request[@"files"] = files;
                [pages removeObjectForKey:key];
            }
        } else if (input[@"page"] && [page[@"cursor"] length]) request[@"cursor"] = page[@"cursor"];
    } else return failure(@"invalid");
    request[@"action"] = action;
    SiteOperation *op = [SiteOperation new];
    op.request = request;
    op.ticket = NSUUID.UUID.UUIDString;
    pendingSite[key] = op;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        @autoreleasepool {
            op.result = performSite(op, auth, secret) ?: failure(@"network");
        }
    });
    return @{@"ticket":op.ticket};
}

void site_command(const void *bytes, size_t size, char *reply, size_t capacity) {
    @autoreleasepool {
        NSDictionary *input = jsonObject([NSData dataWithBytes:bytes length:size]);
        NSDictionary *answer = siteRequest(input);
        NSData *data = [NSJSONSerialization dataWithJSONObject:answer options:0 error:NULL];
        if (!data || data.length + 7 > capacity) strcpy(reply, "1 ok {\"error\":\"limit\"}\n");
        else snprintf(reply, capacity, "1 ok %.*s\n", (int)data.length, (const char *)data.bytes);
    }
}
