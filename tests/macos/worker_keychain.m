// Contract probe for the Security.framework boundary. Never access a real item.
#import <Foundation/Foundation.h>
#import <Security/Security.h>
#import <LocalAuthentication/LocalAuthentication.h>

static unsigned calls;
static bool refuseDeletion;
static NSString *added;
static void inspect(CFDictionaryRef attributes, unsigned bit) {
    NSDictionary *query = (__bridge NSDictionary *)attributes;
    LAContext *context = query[(__bridge id)kSecUseAuthenticationContext];
    if (![query[(__bridge id)kSecClass] isEqual:(__bridge id)kSecClassGenericPassword] ||
        ![query[(__bridge id)kSecAttrService] isEqual:@"org.blood.bdsm.accounts"] ||
        ![query[(__bridge id)kSecAttrAccount] hasPrefix:@"7-"] ||
        !context.interactionNotAllowed) exit(1);
    calls |= bit;
}

static OSStatus updateItem(CFDictionaryRef query, CFDictionaryRef values) {
    inspect(query, 1);
    if (!CFDictionaryContainsKey(values, kSecValueData)) exit(2);
    return errSecItemNotFound;
}
static OSStatus addItem(CFDictionaryRef query, CFTypeRef *item) {
    inspect(query, 2);
    added = ((__bridge NSDictionary *)query)[(__bridge id)kSecAttrAccount];
    if (!CFDictionaryContainsKey(query, kSecValueData)) exit(3);
    return errSecSuccess;
}
static OSStatus readItem(CFDictionaryRef query, CFTypeRef *item) {
    inspect(query, 4);
    *item = CFBridgingRetain([@"test" dataUsingEncoding:NSUTF8StringEncoding]);
    return errSecSuccess;
}
static OSStatus deleteItem(CFDictionaryRef query) {
    inspect(query, 8);
    if (refuseDeletion) return errSecInteractionNotAllowed;
    return errSecSuccess;
}
#define SecItemUpdate updateItem
#define SecItemAdd addItem
#define SecItemCopyMatching readItem
#define SecItemDelete deleteItem
#include "../../apps/bdsm/access.m"

#include "../../apps/bdsm/schema.h"
bool testing = false;
char executable[4096];
int main(void) {
    @autoreleasepool {
        if (keychain(SAVE, @"7-fixture", [NSData dataWithBytes:"a" length:1]) ||
            keychain(ACCESS, @"7-fixture", nil) || keychain(DISCONNECT, @"7-fixture", nil) ||
            calls != 15) return 4;
        if (sqlite3_open(":memory:", &store) || !execute(schema1) || !execute(schema2) ||
            !execute("INSERT INTO sites(id,domain,alias,mode) VALUES(1,'example.invalid','a','read');"
                     "INSERT INTO accounts(id,site,alias) VALUES(7,1,'test');"
                     "CREATE TEMP TRIGGER reject_save BEFORE UPDATE ON accounts "
                     "BEGIN SELECT RAISE(ROLLBACK,'fixture'); END;")) return 5;
        testing = true;
        if (!account_action(SAVE, 7, "test", 4) || key_available(7)) return 6;
        testing = false;
        NSString *old = reference(7);
        if (!account_action(SAVE, 7, "test", 4) || ![old isEqual:reference(7)] ||
            [added isEqual:old] || key_available(7)) return 7;
        if (!execute("DROP TRIGGER reject_save") || account_action(SAVE, 7, "test", 4) ||
            !key_available(7) || ![added isEqual:reference(7)]) return 8;
        if (![refreshSecret(7) isEqual:@"test"]) return 10;
        refuseDeletion = true;
        if (!account_action(DISCONNECT, 7, NULL, 0) || key_available(7)) return 9;
        sqlite3_close(store);
    }
    return 0;
}
