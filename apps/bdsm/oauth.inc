// Executed outside the worker loop. All networking uses fixed hosts. Test
// profiles have neither a system browser nor an external fallback.
#include <arpa/inet.h>
#include <poll.h>
#include <sys/socket.h>
#include <Security/Security.h>

static NSString *appKey(void) {
    if (testing) return apiHost(NO) ? @"synthetic" : nil;
#ifndef BDSM_DROPBOX_QUALIFICATION
    // Only explicitly compiled qualification builds may contact Dropbox.
    return nil;
#else
    NSString *key = NSProcessInfo.processInfo.environment[@"BDSM_DROPBOX_APP_KEY"];
    return key.length && [key rangeOfCharacterFromSet:NSCharacterSet.alphanumericCharacterSet.invertedSet].location == NSNotFound ? key : nil;
#endif
}

static NSString *form(NSDictionary *args) {
    NSMutableArray *pairs = [NSMutableArray new];
    NSCharacterSet *allowed = NSCharacterSet.alphanumericCharacterSet;
    for (NSString *key in args)
        [pairs addObject:[NSString stringWithFormat:@"%@=%@", key,
            [args[key] stringByAddingPercentEncodingWithAllowedCharacters:allowed]]];
    return [pairs componentsJoinedByString:@"&"];
}

static size_t collectJSON(char *bytes, size_t unit, size_t count, void *context) {
    NSMutableData *data = (__bridge NSMutableData *)context;
    size_t size = unit * count;
    if (size > 1024 * 1024 - data.length) return 0;
    [data appendBytes:bytes length:size];
    return size;
}

static NSDictionary *rpc(NSString *path, NSString *token, NSDictionary *args) {
    NSString *url = [apiHost(NO) stringByAppendingString:path];
    if (!url) return nil;
    BOOL oauth = [path isEqual:@"/oauth2/token"];
    NSData *body = oauth ? [form(args) dataUsingEncoding:NSUTF8StringEncoding] :
        args ? [NSJSONSerialization dataWithJSONObject:args options:0 error:NULL] :
        [@"null" dataUsingEncoding:NSUTF8StringEncoding];
    NSMutableData *result = [NSMutableData new];
    CURL *curl = curl_easy_init();
    if (!curl) return nil;
    struct curl_slist *headers = NULL;
    long code = 0;
    bool ok = body && (!token || addHeader(&headers, [@"Authorization: Bearer " stringByAppendingString:token])) &&
        (oauth || addHeader(&headers, @"Content-Type: application/json")) &&
        !curl_easy_setopt(curl, CURLOPT_HTTPHEADER, headers) &&
        !curl_easy_setopt(curl, CURLOPT_URL, url.UTF8String) &&
        !curl_easy_setopt(curl, CURLOPT_PROXY, "") &&
        !curl_easy_setopt(curl, CURLOPT_NOSIGNAL, 1L) &&
        !curl_easy_setopt(curl, CURLOPT_TIMEOUT, 20L) &&
        !curl_easy_setopt(curl, CURLOPT_POSTFIELDSIZE, (long)body.length) &&
        !curl_easy_setopt(curl, CURLOPT_POSTFIELDS, body.bytes) &&
        !curl_easy_setopt(curl, CURLOPT_WRITEFUNCTION, collectJSON) &&
        !curl_easy_setopt(curl, CURLOPT_WRITEDATA, (__bridge void *)result) &&
        !curl_easy_perform(curl) && !curl_easy_getinfo(curl, CURLINFO_RESPONSE_CODE, &code);
    curl_easy_cleanup(curl);
    curl_slist_free_all(headers);
    if (ok && code == 400 && [path isEqual:@"/oauth2/token"] &&
        [args[@"grant_type"] isEqual:@"refresh_token"] && [jsonObject(result)[@"error"] isEqual:@"invalid_grant"])
        return @{@"invalidGrant":@YES};
    if (code == 401) return @{@"unauthorized":@YES};
    if (code == 403 && [path isEqual:@"/2/files/get_metadata"]) return @{@"denied":@YES};
    if (!ok || code != 200) return nil;
    if ([path isEqual:@"/2/auth/token/revoke"]) return @{};
    return jsonObject(result);
}

static NSString *base64url(const void *bytes, NSUInteger length) {
    NSString *s = [[NSData dataWithBytes:bytes length:length] base64EncodedStringWithOptions:0];
    return [[[s stringByReplacingOccurrencesOfString:@"+" withString:@"-"]
               stringByReplacingOccurrencesOfString:@"/" withString:@"_"]
               stringByReplacingOccurrencesOfString:@"=" withString:@""];
}

static NSString *callback(NSString *query, NSString *state) {
    int fd = socket(AF_INET, SOCK_STREAM, 0);
    if (fd < 0) return nil;
    fcntl(fd, F_SETFD, FD_CLOEXEC);
    struct sockaddr_in address = { .sin_family = AF_INET, .sin_port = htons(53682),
                                   .sin_addr.s_addr = htonl(INADDR_LOOPBACK) };
    NSString *code = nil;
    @try {
        int reuse = 1;
        if (setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &reuse, sizeof reuse)) return nil;
        if (bind(fd, (struct sockaddr *)&address, sizeof address) || listen(fd, 1)) return nil;
        NSURL *url = [NSURL URLWithString:[@"https://www.dropbox.com/oauth2/authorize?" stringByAppendingString:query]];
        if (![NSWorkspace.sharedWorkspace openURL:url]) return nil;
        struct pollfd p = { .fd = fd, .events = POLLIN };
        if (poll(&p, 1, 180000) != 1) return nil;
        int client = accept(fd, NULL, NULL);
        if (client < 0) return nil;
        char data[8192];
        size_t used = 0;
        p.fd = client;
        Number deadline = now() + 3000;
        while (used < sizeof data && now() < deadline && poll(&p, 1, 500) == 1) {
            ssize_t n = recv(client, data + used, sizeof data - used, 0);
            if (n <= 0) break;
            used += n;
            if (memmem(data, used, "\r\n\r\n", 4)) break;
        }
        NSString *request = [[NSString alloc] initWithBytes:data length:used encoding:NSASCIIStringEncoding];
        NSArray *line = [[request componentsSeparatedByString:@"\r\n"].firstObject componentsSeparatedByString:@" "];
        if (line.count == 3 && [line[0] isEqual:@"GET"] && [line[1] hasPrefix:@"/callback?"] &&
            [request.lowercaseString containsString:@"\r\nhost: 127.0.0.1:53682\r\n"]) {
            NSURLComponents *parts = [NSURLComponents componentsWithString:line[1]];
            NSMutableDictionary *items = [NSMutableDictionary new];
            for (NSURLQueryItem *item in parts.queryItems) {
                if (items[item.name] || !item.value) { [items removeAllObjects]; break; }
                items[item.name] = item.value;
            }
            if ([state isEqual:items[@"state"]] && !items[@"error"]) code = items[@"code"];
        }
        const char *response = "HTTP/1.1 200 OK\r\nCache-Control: no-store\r\nConnection: close\r\n\r\nKembali ke BDSM.";
        send(client, response, strlen(response), MSG_DONTWAIT);
        close(client);
    } @finally {
        close(fd);
    }
    return code;
}

static NSDictionary *authorize(NSString *refresh) {
    NSString *key = appKey();
    if (!key) return nil;
    NSDictionary *args;
    if (refresh) {
        args = @{@"grant_type":@"refresh_token", @"client_id":key, @"refresh_token":refresh};
    } else {
        unsigned char bytes[64], digest[32];
        if (SecRandomCopyBytes(kSecRandomDefault, sizeof bytes, bytes)) return nil;
        NSString *verifier = base64url(bytes, 32), *state = base64url(bytes + 32, 32);
        CC_SHA256(verifier.UTF8String, (CC_LONG)verifier.length, digest);
        NSString *redirect = @"http://127.0.0.1:53682/callback";
        NSDictionary *params = @{@"client_id":key, @"response_type":@"code", @"state":state,
            @"redirect_uri":redirect, @"code_challenge_method":@"S256", @"code_challenge":base64url(digest, 32),
            @"scope":@"account_info.read files.metadata.read files.content.read", @"token_access_type":@"offline",
            @"force_reapprove":@"true"};
        NSString *code;
        if (testing) {
            NSDictionary *fixture = rpc(@"/synthetic/authorize", nil, params);
            code = [state isEqual:fixture[@"state"]] ? fixture[@"code"] : nil;
        } else code = callback(form(params), state);
        if (!clean(code) || !code.length) return nil;
        args = @{@"grant_type":@"authorization_code", @"client_id":key, @"redirect_uri":redirect,
                 @"code":code, @"code_verifier":verifier};
    }
    NSDictionary *result = rpc(@"/oauth2/token", nil, args);
    if (result[@"invalidGrant"]) return result;
    NSString *token = result[@"access_token"], *secret = refresh ?: result[@"refresh_token"];
    NSNumber *ttl = result[@"expires_in"];
    if (!clean(token) || !token.length || !clean(secret) || !secret.length ||
        ![ttl isKindOfClass:NSNumber.class] || ttl.integerValue <= 0 || ttl.integerValue > 86400) return nil;
    NSString *account = rpc(@"/2/users/get_current_account", token, nil)[@"account_id"];
    if (!clean(account) || !account.length || (!refresh && ![account isEqual:result[@"account_id"]])) return nil;
    return @{@"provider":account, @"token":token, @"refresh":secret, @"expires":@(now() + ttl.integerValue * 1000)};
}
