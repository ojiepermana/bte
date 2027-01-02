// Immutable provider evidence. The worker creates this from a listing or
// its own database. Never deserialize an authorization context from IPC.
static NSDictionary *jsonObject(NSData *data) {
    id value = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL] : nil;
    return [value isKindOfClass:NSDictionary.class] ? value : nil;
}

static BOOL fileMatches(NSDictionary *snapshot, NSDictionary *meta) {
    if (![meta isKindOfClass:NSDictionary.class] || [meta[@"is_downloadable"] isEqual:@NO] ||
        (meta[@".tag"] && ![meta[@".tag"] isEqual:@"file"])) return NO;
    for (NSString *key in @[@"id", @"rev", @"size", @"content_hash"])
        if (![snapshot[key] isEqual:meta[key]]) return NO;
    return YES;
}

static NSString *apiHost(BOOL content) {
    if (testing) {
        const char *port = getenv("BDSM_TEST_SITE_PORT");
        if (!port || !*port || strspn(port, "0123456789") != strlen(port) ||
            strlen(port) > 5 || atoi(port) < 1024 || atoi(port) > 65535) return nil;
        return [NSString stringWithFormat:@"http://127.0.0.1:%s", port];
    }
#ifndef BDSM_DROPBOX_QUALIFICATION
    return nil;
#else
    return content ? @"https://content.dropboxapi.com" : @"https://api.dropboxapi.com";
#endif
}

static NSURL *contentURL(void) {
    NSString *url = [apiHost(YES) stringByAppendingString:@"/2/files/download"];
    return url ? [NSURL URLWithString:url] : nil;
}

typedef struct {
    CC_SHA256_CTX block, joined;
    unsigned used;
} ContentHash;

static void startHash(ContentHash *hash) {
    CC_SHA256_Init(&hash->block);
    CC_SHA256_Init(&hash->joined);
    hash->used = 0;
}

static void endBlock(ContentHash *hash) {
    unsigned char digest[32];
    CC_SHA256_Final(digest, &hash->block);
    CC_SHA256_Update(&hash->joined, digest, sizeof digest);
    CC_SHA256_Init(&hash->block);
    hash->used = 0;
}

static void appendHash(ContentHash *hash, const unsigned char *data, unsigned length) {
    const unsigned size = 4 * 1024 * 1024;
    while (length) {
        unsigned n = MIN(length, size - hash->used);
        CC_SHA256_Update(&hash->block, data, n);
        hash->used += n;
        length -= n;
        data += n;
        if (hash->used == size) endBlock(hash);
    }
}

static bool addHeader(struct curl_slist **headers, NSString *line) {
    struct curl_slist *next = curl_slist_append(*headers, line.UTF8String);
    if (!next) return false;
    *headers = next;
    return true;
}
