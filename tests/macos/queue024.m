// 024 AC-1..3. The real policy and Blood exports, with synthetic, approved jobs.
#import "../../apps/bdsm/queue.h"
#include "../../apps/bdsm/schema.h"
#include <assert.h>

static Number utc(NSString *iso) {
    NSDate *date = [[NSISO8601DateFormatter new] dateFromString:iso];
    assert(date);
    return date.timeIntervalSince1970;
}

int main(void) {
    @autoreleasepool {
        assert(!sqlite3_open(":memory:", &store));
        assert(execute("PRAGMA foreign_keys=ON") && execute(schema1) && execute(schema2) &&
               execute(schema3) && execute(schema4) && load_policy());
        assert(policy.downloads == 3 && policy.sends == 2 && policy.target == 2);
        if (!execute("INSERT INTO downloads(id,revision,representation,state) VALUES(1,'r','identity','done');"
            "INSERT INTO artifacts VALUES(1,1,'synthetic',1,1,1,0,printf('%064d',0));"
            "INSERT INTO plans VALUES(1,1,'test',x'00');"
            "INSERT INTO destinations(id,domain,alias,mode) VALUES(1,'a','a','test'),(2,'b','b','test');"
            "INSERT INTO jobs(id,plan,destination,profile_version,path,owner,generation,version,state) VALUES"
            "(1,1,1,1,'a','w1',1,1,'queued'),(2,1,1,1,'b','w2',1,1,'queued'),"
            "(3,1,1,1,'c','w3',1,1,'queued'),(4,1,2,1,'d','w4',1,1,'queued');")) { puts(sqlite3_errmsg(store)); return 1; }
        assert(!configure_queue((@{@"zone":@"Asia/Jakarta", @"opens":@1320, @"closes":@360,
                                   @"incoming":@12, @"file_in":@8, @"outgoing":@9, @"file_out":@7})));
        Number start = utc(@"2026-12-05T15:00:00Z"), end = start + 8 * 3600;
        Conditions ready = {true, false, true, true};
        assert(!claim_send(1, 1, start - 89 * 3600, (Conditions){false, false, true, true}));
        // 05:00 local while offline, then 06:00 after 73 hours, just closed.
        assert(!claim_send(1, 1, start - 16 * 3600, ready));
        assert(scalar("SELECT count(*) FROM job_windows") == 0);
        assert(!claim_send(1, 1, start - 1, ready));
        assert(!claim_send(1, 1, start, (Conditions){true, true, true, true}));
        assert(!claim_send(1, 1, start, (Conditions){true, false, false, true}));
        assert(!claim_send(1, 1, start, (Conditions){true, false, true, false}));
        assert(claim_send(1, 1, start, ready) && !claim_send(1, 1, start, ready));
        assert(claim_send(2, 1, end - 1, ready) && !claim_send(4, 1, end - 1, ready));
        assert(send_allowed(1, 2, end - 1, ready) && !send_allowed(1, 2, end, ready));
        assert(scalar("SELECT min(opens) FROM job_windows") == start);
        assert(scalar("SELECT max(closes) FROM job_windows") == end);
        assert(execute("UPDATE jobs SET state='queued',version=3 WHERE state='active'"));
        assert(!configure_queue(@{@"sends":@3}));
        assert(claim_send(1, 3, start, ready) && claim_send(2, 3, start, ready));
        assert(!claim_send(3, 1, start, ready) && claim_send(4, 1, start, ready));
        assert(execute("UPDATE destinations SET version=2 WHERE id=2"));
        assert(!send_allowed(4, 2, start, ready));
        assert(execute("UPDATE jobs SET state='paused'"));
        assert(!claim_send(1, 4, start, ready) && !send_allowed(1, 4, start, ready));
        Usage a = {0}, b = {0};
        assert(charge(&a, Download, 5, 1) == 5 && charge(&a, ReadBack, 5, 1) == 3);
        assert(charge(&b, ReadBack, 8, 1) == 4 && charge(&a, Download, 5, 1) == 0);
        assert(charge(&a, Upload, 10, 1) == 7 && charge(&b, Upload, 10, 1) == 2);
        assert(charge(&b, Download, 8, 2) == 8);
        assert(!configure_queue((@{@"zone":@"America/New_York", @"opens":@75, @"closes":@105})));
        assert(execute("DELETE FROM job_windows; UPDATE jobs SET state='queued' WHERE id=3"));
        assert(claim_send(3, 1, utc(@"2026-11-01T05:15:00Z"), ready));
        assert(send_allowed(3, 2, utc(@"2026-11-01T06:44:59Z"), ready));
        assert(!send_allowed(3, 2, utc(@"2026-11-01T06:45:00Z"), ready));
        assert(execute("UPDATE jobs SET state='queued' WHERE id=3; DELETE FROM job_windows"));
        assert(!configure_queue((@{@"opens":@150, @"closes":@210, @"prefer":@1})));
        assert(execute("UPDATE downloads SET state='queued'"));
        assert(!claim_send(3, 2, utc(@"2026-03-08T07:00:00Z"), ready));
        assert(execute("UPDATE downloads SET state='done'"));
        assert(claim_send(3, 2, utc(@"2026-03-08T07:00:00Z"), ready));
        assert(!send_allowed(3, 3, utc(@"2026-03-08T07:30:00Z"), ready));
        sqlite3_close(store);
        puts("PASS Jakarta overnight, offline 73h, DST fold, metered, power, profile, pause, slots, duplex");
    }
}
