#import "queue.h"

QueuePolicy policy;
static NSTimeZone *zone;

bool load_policy(void) {
    sqlite3_stmt *s = NULL;
    if (sqlite3_prepare_v2(store, "SELECT downloads,sends,target,incoming,outgoing,file_in,file_out,"
        "opens,closes,unmetered,prefer,served,zone FROM queue_policy WHERE id=1", -1, &s, NULL)) return false;
    bool ok = sqlite3_step(s) == SQLITE_ROW;
    if (ok) {
        policy = (QueuePolicy){
            sqlite3_column_int64(s, 0), sqlite3_column_int64(s, 1), sqlite3_column_int64(s, 2),
            sqlite3_column_int64(s, 3), sqlite3_column_int64(s, 4), sqlite3_column_int64(s, 5),
            sqlite3_column_int64(s, 6), sqlite3_column_int64(s, 7), sqlite3_column_int64(s, 8),
            sqlite3_column_int64(s, 9), sqlite3_column_int64(s, 10), sqlite3_column_int64(s, 11)
        };
        const char *name = (const char *)sqlite3_column_text(s, 12);
        zone = name ? [NSTimeZone timeZoneWithName:@(name)] : nil;
    }
    sqlite3_finalize(s);
    return ok && zone;
}

const char *configure_queue(NSDictionary *options) {
    NSArray *fields = @[@"downloads", @"sends", @"target", @"incoming", @"outgoing", @"file_in",
                        @"file_out", @"opens", @"closes", @"unmetered", @"prefer"];
    if (!options.count || scalar("SELECT count(*) FROM downloads WHERE state='active'") != 0 ||
        scalar("SELECT count(*) FROM jobs WHERE state='active'") != 0) return "state";
    if (!execute("BEGIN IMMEDIATE")) return "save-failed";
    for (NSString *key in options) {
        id value = options[key];
        bool valid = false;
        if ([key isEqual:@"zone"]) {
            valid = [value isKindOfClass:NSString.class] &&
                ([value isEqual:@"UTC"] || [NSTimeZone.knownTimeZoneNames containsObject:value]);
        } else if ([fields containsObject:key] && [value isKindOfClass:NSNumber.class]) {
            valid = CFGetTypeID((__bridge CFTypeRef)value) != CFBooleanGetTypeID() &&
                [value isEqual:@([value longLongValue])];
        }
        if (!valid) { execute("ROLLBACK"); return "invalid"; }
        NSString *sql = [NSString stringWithFormat:@"UPDATE queue_policy SET %@=?", key];
        sqlite3_stmt *stmt = NULL;
        int rc = sqlite3_prepare_v2(store, sql.UTF8String, -1, &stmt, NULL);
        if (!rc) rc = [key isEqual:@"zone"] ?
            sqlite3_bind_text(stmt, 1, [value UTF8String], -1, SQLITE_TRANSIENT) :
            sqlite3_bind_int64(stmt, 1, [value longLongValue]);
        if (!rc) rc = sqlite3_step(stmt);
        sqlite3_finalize(stmt);
        if (rc != SQLITE_DONE) {
            execute("ROLLBACK");
            return rc == SQLITE_CONSTRAINT ? "invalid" : "save-failed";
        }
    }
    if (!execute("DELETE FROM host_limits; COMMIT") || !load_policy()) return "save-failed";
    return NULL;
}

static NSDate *boundary(NSCalendar *calendar, NSDate *day, Number minute, bool last) {
    NSDateComponents *parts = [calendar components:NSCalendarUnitYear | NSCalendarUnitMonth |
                                NSCalendarUnitDay fromDate:day];
    parts.hour = minute / 60;
    parts.minute = minute % 60;
    parts.second = 0;
    return [calendar nextDateAfterDate:[day dateByAddingTimeInterval:-1] matchingComponents:parts
                             options:NSCalendarMatchNextTime | (last ? NSCalendarMatchLast : NSCalendarMatchFirst)];
}

// Epoch seconds. Only the current occurrence can be admitted, even after long downtime.
static bool window(Number utc, Number *opens, Number *closes) {
    NSCalendar *calendar = [[NSCalendar alloc] initWithCalendarIdentifier:NSCalendarIdentifierGregorian];
    calendar.timeZone = zone;
    NSDate *today = [calendar startOfDayForDate:[NSDate dateWithTimeIntervalSince1970:utc]];
    for (int offset = 0; offset >= -1; --offset) {
        NSDate *day = [calendar dateByAddingUnit:NSCalendarUnitDay value:offset toDate:today options:0];
        NSDate *end = [calendar dateByAddingUnit:NSCalendarUnitDay value:policy.closes <= policy.opens
                                          toDate:day options:0];
        NSDate *a = boundary(calendar, day, policy.opens, false);
        NSDate *b = boundary(calendar, end, policy.closes, true);
        if (a && b && a.timeIntervalSince1970 <= utc && utc < b.timeIntervalSince1970) {
            *opens = a.timeIntervalSince1970;
            *closes = b.timeIntervalSince1970;
            return true;
        }
    }
    return false;
}

static bool available(Conditions env) {
    return env.online && env.powered && env.approved && !(env.metered && policy.unmetered) &&
        (!policy.prefer || scalar("SELECT count(*) FROM downloads WHERE state IN('queued','active')") == 0);
}

bool claim_send(Number job, Number version, Number utc, Conditions env) {
    Number opens, closes;
    if (!available(env) || !window(utc, &opens, &closes) || !execute("BEGIN IMMEDIATE")) return false;
    char *sql = sqlite3_mprintf(
        "UPDATE jobs SET state='active',version=version+1 WHERE id=%lld AND version=%lld AND state='queued'"
        " AND coalesce(retry_at,0)<=%lld AND profile_version=(SELECT version FROM destinations WHERE id=jobs.destination)"
        " AND (SELECT count(*) FROM jobs WHERE state='active')<%lld"
        " AND (SELECT count(*) FROM jobs j WHERE j.state='active' AND j.destination=jobs.destination)<%lld"
        " AND NOT EXISTS(SELECT 1 FROM job_windows WHERE job=jobs.id AND opens>%lld)",
        job, version, utc, policy.sends, policy.target, opens);
    bool ok = sql && execute(sql) && sqlite3_changes(store) == 1;
    sqlite3_free(sql);
    sql = sqlite3_mprintf("INSERT OR REPLACE INTO job_windows VALUES(%lld,%lld,%lld)", job, opens, closes);
    ok = ok && sql && execute(sql) && execute("COMMIT");
    sqlite3_free(sql);
    if (!ok) execute("ROLLBACK");
    return ok;
}

bool send_allowed(Number job, Number version, Number utc, Conditions env) {
    if (!available(env)) return false;
    char *sql = sqlite3_mprintf("SELECT count(*) FROM jobs j JOIN job_windows w ON j.id=w.job"
        " JOIN destinations d ON d.id=j.destination AND d.version=j.profile_version"
        " WHERE j.id=%lld AND j.version=%lld AND j.state='active' AND w.opens<=%lld AND %lld<w.closes",
        job, version, utc, utc);
    bool ok = sql && scalar(sql) == 1;
    sqlite3_free(sql);
    return ok;
}

extern uint64_t bdsm_allowance(uint64_t, uint64_t, uint64_t, uint64_t, uint32_t, uint64_t);

static Number remaining(Number limit, Number used) {
    return MAX(0, (limit ?: LLONG_MAX) - used);
}

Number charge(Usage *file, Direction direction, Number wanted, Number second) {
    static Usage shared;
    if (second != shared.second) shared = (Usage){ .second = second };
    if (second != file->second) *file = (Usage){ .second = second };
    if (wanted <= 0) return 0;
    Number bytes = bdsm_allowance(remaining(policy.incoming, shared.incoming),
        remaining(policy.outgoing, shared.outgoing), remaining(policy.fileIn, file->incoming),
        remaining(policy.fileOut, file->outgoing), direction, wanted);
    if (direction == Upload) {
        shared.outgoing += bytes;
        file->outgoing += bytes;
    } else {
        shared.incoming += bytes;
        file->incoming += bytes;
    }
    return bytes;
}
