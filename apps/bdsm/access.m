#import <Foundation/Foundation.h>
#import <Security/Security.h>
#import <LocalAuthentication/LocalAuthentication.h>
#include <errno.h>
#include <pwd.h>
#include <sys/stat.h>
#include <unistd.h>
#include "worker.h"

static bool agent(bool enable) {
    NSString *directory = @"LaunchAgents";
    if (!testing) {
        struct passwd *user = getpwuid(geteuid());
        if (!user) return false;
        directory = [[NSString stringWithUTF8String:user->pw_dir] stringByAppendingString:@"/Library/LaunchAgents"];
    }
    const char *dir = directory.fileSystemRepresentation;
    if (enable && mkdir(dir, 0700) && errno != EEXIST) return false;
    struct stat st;
    if (lstat(dir, &st)) return !enable && errno == ENOENT;
    if (!S_ISDIR(st.st_mode) || st.st_uid != geteuid() || (st.st_mode & 0022)) return false;
    NSString *path = [directory stringByAppendingPathComponent:@"org.blood.bdsm.plist"];
    const char *name = path.fileSystemRepresentation;
    if (!lstat(name, &st) && (!S_ISREG(st.st_mode) || st.st_nlink != 1 || st.st_uid != geteuid())) return false;
    if (!enable) return unlink(name) == 0 || errno == ENOENT;
    NSMutableDictionary *entry = [NSMutableDictionary dictionaryWithDictionary:@{
        @"Label": @"org.blood.bdsm", @"RunAtLoad": @YES,
        @"ProgramArguments": @[[NSString stringWithUTF8String:executable], @"--login"]
    }];
    if (testing) entry[@"EnvironmentVariables"] = @{@"BDSM_TEST_ROOT": NSFileManager.defaultManager.currentDirectoryPath};
    return [entry writeToFile:path atomically:YES] && chmod(name, 0600) == 0;
}

bool preference(bool login, bool value) {
    @autoreleasepool {
        if (!login) return execute(value ? "UPDATE settings SET background=1" : "UPDATE settings SET background=0");
        // The database opt-in is authoritative, even if a stale plist survives.
        if (!value) return execute("UPDATE settings SET login=0") && agent(false);
        return agent(true) && execute("UPDATE settings SET login=1");
    }
}

// Keys are scoped by an application-fixed service and an opaque per-account
// reference, independent of domain, alias and reusable local row numbers.
static NSString *reference(Number account) {
    sqlite3_stmt *s = NULL;
    if (sqlite3_prepare_v2(store, "SELECT credential_ref FROM accounts WHERE id=?", -1, &s, NULL)) return nil;
    sqlite3_bind_int64(s, 1, account);
    NSString *key = nil;
    if (sqlite3_step(s) == SQLITE_ROW && sqlite3_column_bytes(s, 0) == 32) {
        const char *ref = (const char *)sqlite3_column_text(s, 0);
        if (strspn(ref, "0123456789ABCDEF") == 32) key = [NSString stringWithFormat:@"%lld-%s", account, ref];
    }
    sqlite3_finalize(s);
    return key;
}

static OSStatus itemAction(enum action op, NSString *key, NSData *secret, NSData **result) {
    if (testing) return errSecNotAvailable;
    LAContext *context = [LAContext new];
    context.interactionNotAllowed = YES;
    NSDictionary *query = @{
        (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService: @"org.blood.bdsm.accounts",
        (__bridge id)kSecAttrAccount: key,
        (__bridge id)kSecUseAuthenticationContext: context
    };
    OSStatus status;
    if (op == DISCONNECT) status = SecItemDelete((__bridge CFDictionaryRef)query);
    else if (op == ACCESS) {
        NSMutableDictionary *read = [NSMutableDictionary dictionaryWithDictionary:query];
        read[(__bridge id)kSecReturnData] = @YES;
        CFTypeRef item = NULL;
        status = SecItemCopyMatching((__bridge CFDictionaryRef)read, &item);
        if (item && result) *result = CFBridgingRelease(item);
        else if (item) CFRelease(item);
    } else {
        NSDictionary *values = @{ (__bridge id)kSecValueData: secret };
        status = SecItemUpdate((__bridge CFDictionaryRef)query, (__bridge CFDictionaryRef)values);
        if (status == errSecItemNotFound) {
            NSMutableDictionary *item = [NSMutableDictionary dictionaryWithDictionary:query];
            [item addEntriesFromDictionary:values];
            status = SecItemAdd((__bridge CFDictionaryRef)item, NULL);
        }
    }
    return status;
}

static OSStatus keychain(enum action op, NSString *key, NSData *secret) {
    return itemAction(op, key, secret, NULL);
}

static NSMutableDictionary *session;

NSString *refreshSecret(Number account) {
    NSString *key = reference(account);
    if (!key) return nil;
    NSData *data = session[key];
    char sql[128];
    snprintf(sql, sizeof sql, "SELECT connected FROM accounts WHERE id=%lld", account);
    if (!data && scalar(sql) == 1) itemAction(ACCESS, key, nil, &data);
    return data ? [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] : nil;
}

bool key_available(Number account) {
    @autoreleasepool {
        NSString *key = reference(account);
        char query[128];
        snprintf(query, sizeof query, "SELECT connected FROM accounts WHERE id=%lld", account);
        return key && (session[key] || (scalar(query) == 1 && keychain(ACCESS, key, nil) == errSecSuccess));
    }
}

// Commit the opaque reference, authorization and queue transition together.
// A temporary login wakes the queue without authorizing a key after restart.
static bool connected(Number account, bool enabled, NSString *replacement) {
    sqlite3_stmt *s = NULL;
    if (!execute("BEGIN IMMEDIATE")) return false;
    bool ok = !sqlite3_prepare_v2(store, "UPDATE accounts SET connected=?1 IS NOT NULL,"
        " credential_ref=coalesce(?1,credential_ref) WHERE id=?2", -1, &s, NULL) &&
        !sqlite3_bind_text(s, 1, replacement.UTF8String, -1, SQLITE_TRANSIENT) &&
        !sqlite3_bind_int64(s, 2, account) && sqlite3_step(s) == SQLITE_DONE &&
        sqlite3_changes(store) == 1;
    sqlite3_finalize(s);
    char sql[300];
    bool official = false;
    if (enabled && scalar("PRAGMA user_version") >= 5) {
        snprintf(sql, sizeof sql, "SELECT count(*) FROM dropbox_accounts WHERE account=%lld", account);
        official = scalar(sql) != 0;
    }
    snprintf(sql, sizeof sql,
        "UPDATE downloads SET version=version+1,state='%s',reason=%s WHERE account=%lld AND %s; COMMIT;",
        enabled ? "queued" : "waiting", enabled ? "NULL" : "'login'", account,
        official ? "0" : enabled ? "state='waiting' AND reason='login'" : "state IN ('queued','active')");
    if (ok && execute(sql)) return true;
    if (!sqlite3_get_autocommit(store)) execute("ROLLBACK");
    return false;
}

static const char *revoke_key(NSString *key) {
    OSStatus status = keychain(DISCONNECT, key, nil);
    return status == errSecSuccess || status == errSecItemNotFound ? NULL : "revoke-failed";
}

const char *account_action(enum action op, Number account, const void *secret, size_t size) {
    @autoreleasepool {
        NSString *key = reference(account);
        if (!key) return "missing";
        if (op == ACCESS) {
            if (key_available(account)) return NULL;
            return connected(account, false, nil) ? "login-required" : "save-failed";
        }
        if (op == SAVE) {
            NSData *data = [NSData dataWithBytes:secret length:size];
            // Stage a new item. Until COMMIT the worker can only authorize
            // the previous key, including after a crash or a failed save.
            NSString *ref = [NSUUID.UUID.UUIDString stringByReplacingOccurrencesOfString:@"-" withString:@""];
            NSString *next = [NSString stringWithFormat:@"%lld-%@", account, ref];
            if ([key isEqual:next]) return "save-failed";
            if (keychain(SAVE, next, data) != errSecSuccess) {
                if (!connected(account, true, nil)) return "save-failed";
                if (!session) session = [NSMutableDictionary new];
                session[key] = data;
                return NULL;
            }
            if (!connected(account, true, ref)) {
                revoke_key(next);
                return "save-failed";
            }
            [session removeObjectForKey:key];
            return revoke_key(key);
        }
        if (!connected(account, false, nil)) return "save-failed";
        [session removeObjectForKey:key];
        return testing ? NULL : revoke_key(key);
    }
}
