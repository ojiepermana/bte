// Contract probe for the Security.framework boundary. Never access a real item.
#import <Foundation/Foundation.h>
#import <Security/Security.h>
#import <LocalAuthentication/LocalAuthentication.h>

static unsigned calls;
static void inspect(CFDictionaryRef attributes, unsigned bit) {
    NSDictionary *query = (__bridge NSDictionary *)attributes;
    LAContext *context = query[(__bridge id)kSecUseAuthenticationContext];
    if (![query[(__bridge id)kSecClass] isEqual:(__bridge id)kSecClassGenericPassword] ||
        ![query[(__bridge id)kSecAttrService] isEqual:@"org.blood.bdsm.accounts"] ||
        ![query[(__bridge id)kSecAttrAccount] isEqual:@"7-fixture"] ||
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
    if (!CFDictionaryContainsKey(query, kSecValueData)) exit(3);
    return errSecSuccess;
}
static OSStatus readItem(CFDictionaryRef query, CFTypeRef *item) {
    inspect(query, 4);
    return errSecSuccess;
}
static OSStatus deleteItem(CFDictionaryRef query) {
    inspect(query, 8);
    return errSecSuccess;
}
#define SecItemUpdate updateItem
#define SecItemAdd addItem
#define SecItemCopyMatching readItem
#define SecItemDelete deleteItem
#include "../../apps/bdsm/access.m"

bool testing = false;
int main(void) {
    @autoreleasepool {
        if (keychain(SAVE, @"7-fixture", [NSData dataWithBytes:"a" length:1]) ||
            keychain(ACCESS, @"7-fixture", nil) || keychain(DISCONNECT, @"7-fixture", nil) ||
            calls != 15) return 4;
    }
    return 0;
}
