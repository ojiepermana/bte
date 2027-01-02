// A local browser double exercises the actual callback listener without
// opening a browser, using a credential store or contacting Dropbox.
#import <Foundation/Foundation.h>
#include <arpa/inet.h>
#include <CommonCrypto/CommonDigest.h>
#include <curl/curl.h>
#include <fcntl.h>
#include <unistd.h>
typedef long long Number;
static bool testing;
static Number now(void) { return clock_gettime_nsec_np(CLOCK_MONOTONIC) / 1000000; }
static bool clean(NSString *value) { return value.length != 0; }
#include "../../apps/bdsm/dropbox.inc"

static NSString *answer;
@interface LocalBrowser : NSObject
+ (instancetype)sharedWorkspace;
- (BOOL)openURL:(NSURL *)url;
@end
@implementation LocalBrowser
+ (instancetype)sharedWorkspace { return [self new]; }
- (BOOL)openURL:(NSURL *)url {
    if (![url.host isEqual:@"www.dropbox.com"]) return NO;
    int fd = socket(AF_INET, SOCK_STREAM, 0);
    struct sockaddr_in address = { .sin_family = AF_INET, .sin_port = htons(53682),
                                   .sin_addr.s_addr = htonl(INADDR_LOOPBACK) };
    if (fd < 0 || connect(fd, (struct sockaddr *)&address, sizeof address)) exit(3);
    NSString *line = [NSString stringWithFormat:@"GET /callback?%@ HTTP/1.1\r\nHost: 127.0.0.1:53682\r\n\r\n", answer];
    if (write(fd, line.UTF8String, line.length) != line.length) exit(4);
    shutdown(fd, SHUT_WR);
    close(fd);
    return YES;
}
@end
#define NSWorkspace LocalBrowser
#include "../../apps/bdsm/oauth.inc"

int main(void) {
    @autoreleasepool {
        signal(SIGPIPE, SIG_IGN);
        if (appKey() || apiHost(YES) || apiHost(NO)) return 1;
        answer = @"state=correct&code=fixture";
        if (![callback(@"", @"correct") isEqual:@"fixture"]) return 2;
        for (NSString *bad in @[@"state=wrong&code=x", @"state=correct&state=correct&code=x",
                                @"state=correct&error=denied&code=x"]) {
            answer = bad;
            if (callback(@"", @"correct")) return 5;
        }
    }
    return 0;
}
