// Called only from the single worker loop, after detaching completed handles.
extern uint64_t bdsm_retry_time(uint64_t, uint64_t, uint64_t, uint64_t);

static Number utcMillis(void) {
    return (Number)(NSDate.date.timeIntervalSince1970 * 1000);
}

static Number retryAfter(NSString *value, Number utc) {
    if (!value.length) return 0;
    Number seconds;
    if (parseLength(value, &seconds))
        return seconds > (LLONG_MAX - utc) / 1000 ? LLONG_MAX : utc + seconds * 1000;
    if ([value rangeOfCharacterFromSet:NSCharacterSet.decimalDigitCharacterSet.invertedSet].location == NSNotFound)
        return LLONG_MAX;
    time_t date = curl_getdate(value.UTF8String, NULL);
    return date < 0 ? 0 : date > LLONG_MAX / 1000 ? LLONG_MAX : date * 1000;
}

static void deferStream(PublicStream *s, Request *failed) {
    Number utc = utcMillis(), server = retryAfter(failed->fields[@"retry-after"], utc);
    Number due = bdsm_retry_time(s->attempts, utc, arc4random_uniform(1000), server);
    bool exhausted = !due || due == LLONG_MAX;
    Number slots = MAX(1, s->hostLimit / 2);
    NSString *host = opaque(s->url.host);
    if (!run("BEGIN IMMEDIATE; INSERT OR REPLACE INTO host_limits VALUES(%Q,%lld);"
             "UPDATE http_queue SET due=%lld WHERE download=%lld;"
             "UPDATE downloads SET state=%Q,reason=%Q,version=version+1 WHERE id=%lld; COMMIT",
             host.UTF8String, slots, exhausted ? server : due, s->identifier,
             exhausted ? "waiting" : "queued", exhausted ? "exhausted" : "backoff", s->identifier)) {
        execute("ROLLBACK");
        removeStream(s, "disk");
        return;
    }
    for (PublicStream *other in streams)
        if ([other->url.host isEqual:s->url.host]) other->hostLimit = slots;
    if (exhausted) { removeStream(s, NULL); return; }
    // Only buffered ranges or a GET with no accepted bytes can be replayed.
    for (Request *r in [s->active arrayByAddingObject:failed]) {
        if (r != failed) curl_multi_remove_handle(multi, r->easy);
        if (s->validator) {
            if (r->start == r->end) s->completeProbe = YES;
            else gap(s, r->start, r->end);
        }
    }
    [s->active removeAllObjects];
    s->admitted = NO;
    s->due = due;
    s->rate.limit = 1;
    s->rate.trial = false;
    s->rate.baseline = 0;
    s->rate.sample = now();
    s->rate.measured = s->bytes;
}

static bool networkReady(PublicStream *s) {
    if (testing && !access("offline", F_OK)) return false;
    if ([@[@"localhost", @"127.0.0.1", @"::1"] containsObject:s->url.host]) return true;
    struct sockaddr_in address = { .sin_len = sizeof address, .sin_family = AF_INET };
    SCNetworkReachabilityRef route = SCNetworkReachabilityCreateWithAddress(NULL, (struct sockaddr *)&address);
    SCNetworkReachabilityFlags flags = 0;
    bool ready = route && SCNetworkReachabilityGetFlags(route, &flags) &&
        (flags & kSCNetworkReachabilityFlagsReachable);
    if (route) CFRelease(route);
    return ready;
}

static void admit(void) {
    Number free = policy.downloads;
    for (PublicStream *s in streams) if (s->admitted) free--;
    while (free > 0) {
        PublicStream *best = nil;
        Number utc = utcMillis();
        for (PublicStream *s in streams) {
            if (s->admitted || s->due > utc || s->checkAfter > now() || connectionsLeft(s) <= 0) continue;
            if (!networkReady(s)) { s->checkAfter = now() + 1000; continue; }
            Number difference = !best || policy.served % 4 == 3 ? 0 : s->priority - best->priority;
            if (!best || difference > 0 || (!difference && s->identifier < best->identifier)) best = s;
        }
        if (!best) return;
        if (!writable(best)) { removeStream(best, "disk"); continue; }
        if (!run("BEGIN IMMEDIATE; UPDATE downloads SET state='active',reason=NULL,version=version+1 "
                 "WHERE id=%lld; UPDATE queue_policy SET served=served+1; COMMIT", best->identifier)) {
            execute("ROLLBACK");
            removeStream(best, "disk");
            continue;
        }
        best->admitted = YES;
        policy.served++;
        schedule(best);
        free--;
    }
}
