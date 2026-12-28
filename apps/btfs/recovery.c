#include "worker.h"
#include <CommonCrypto/CommonDigest.h>
#include <fcntl.h>
#include <limits.h>
#include <stdio.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>
#include <uuid/uuid.h>

#define value sqlite3_column_int64
static const char *text(sqlite3_stmt *s, int column) {
    const char *str = (const char *)sqlite3_column_text(s, column);
    return str && strlen(str) == (size_t)sqlite3_column_bytes(s, column) ? str : "";
}

static bool matches(int fd, Number start, Number length, const char *expected) {
    CC_SHA256_CTX context;
    CC_SHA256_Init(&context);
    unsigned char buffer[65536];
    while (length > 0) {
        size_t chunk = length > (Number)sizeof buffer ? sizeof buffer : (size_t)length;
        ssize_t count = pread(fd, buffer, chunk, start);
        if (count <= 0) return false;
        CC_SHA256_Update(&context, buffer, (CC_LONG)count);
        start += count;
        length -= count;
    }
    unsigned char digest[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256_Final(digest, &context);
    char hex[2 * CC_SHA256_DIGEST_LENGTH + 1];
    for (size_t i = 0; i < sizeof digest; i++) snprintf(hex + i * 2, 3, "%02x", digest[i]);
    return !strcmp(hex, expected);
}

// Count only the union of verified, flushed ranges, as in BTE-010.
static bool ranges(int fd, Number transfer, Number length, Number progress) {
    sqlite3_stmt *s = NULL;
    if (sqlite3_prepare_v2(store, "SELECT start,length,sha256 FROM segments "
        "WHERE transfer=? ORDER BY start", -1, &s, NULL)) return false;
    sqlite3_bind_int64(s, 1, transfer);
    Number total = 0, covered = 0;
    int result;
    while ((result = sqlite3_step(s)) == SQLITE_ROW) {
        Number start = value(s, 0), size = value(s, 1);
        if (start > length || size > length - start || !matches(fd, start, size, text(s, 2))) break;
        Number end = start + size;
        if (end > covered) {
            total += end - (start < covered ? covered : start);
            covered = end;
        }
    }
    sqlite3_finalize(s);
    return result == SQLITE_DONE && total == progress;
}

static bool check_files(bool work) {
    sqlite3_stmt *s = NULL;
    const char *query = work
        ? "SELECT name,device,inode,length,id,progress FROM transfers WHERE name IS NOT NULL"
        : "SELECT path,device,inode,length,sha256,id,transfer FROM artifacts";
    if (sqlite3_prepare_v2(store, query, -1, &s, NULL)) return false;
    int result;
    while ((result = sqlite3_step(s)) == SQLITE_ROW) {
        const char *name = text(s, 0);
        char path[PATH_MAX];
        if (work) {
            if (!*name || strchr(name, '/') || strlen(name) > NAME_MAX) break;
            snprintf(path, sizeof path, "staging/%s", name);
        } else {
            if (*name != '/' || strlcpy(path, name, sizeof path) >= sizeof path) break;
        }
        int fd = open(path, O_RDONLY | O_NONBLOCK | O_NOFOLLOW_ANY);
        if (fd < 0) break;
        struct stat st, after;
        bool ok = !fstat(fd, &st) && S_ISREG(st.st_mode) && st.st_dev == value(s, 1) &&
            st.st_ino == (ino_t)value(s, 2) && st.st_size == value(s, 3) &&
            (!work || (st.st_uid == geteuid() && st.st_nlink == 1 && !(st.st_mode & 0077))) &&
            (work ? ranges(fd, value(s, 4), st.st_size, value(s, 5)) : matches(fd, 0, st.st_size, text(s, 4))) &&
            (work ? protects_work(value(s, 4), path, &st)
                  : protects_sources(value(s, 5), value(s, 6), path, &st)) &&
            !lstat(path, &after) && after.st_ino == st.st_ino && after.st_dev == st.st_dev &&
            after.st_ctimespec.tv_sec == st.st_ctimespec.tv_sec &&
            after.st_ctimespec.tv_nsec == st.st_ctimespec.tv_nsec;
        close(fd);
        if (!ok) break;
    }
    sqlite3_finalize(s);
    return result == SQLITE_DONE;
}

// Format 006 has one immutable reservation generation per owner. Recovery
// reads the existing registry only. No registration or release on mismatch.
static bool check_rights(void) {
    Number count = scalar("SELECT count(*) FROM reservations");
    if (count <= 0) return count == 0;
    const char *directory = testing ? "shared" : "../org.blood.reservations";
    struct stat st;
    if (lstat(directory, &st) || !S_ISDIR(st.st_mode) || st.st_uid != geteuid() ||
        (st.st_mode & 0077)) return false;
    char path[PATH_MAX];
    snprintf(path, sizeof path, "%s/rights.sqlite", directory);
    if (lstat(path, &st) || !S_ISREG(st.st_mode) || st.st_nlink != 1 || st.st_uid != geteuid()) return false;
    sqlite3 *db = NULL;
    sqlite3_stmt *local = NULL, *remote = NULL;
    bool ok = false;
    if (sqlite3_open_v2(path, &db, SQLITE_OPEN_READONLY | SQLITE_OPEN_NOFOLLOW, NULL) ||
        sqlite3_exec(db, "BEGIN", NULL, NULL, NULL) ||
        sqlite3_prepare_v2(store, "SELECT owner,generation,resource,access FROM reservations "
                           "ORDER BY owner,resource", -1, &local, NULL) ||
        sqlite3_prepare_v2(db, "SELECT generation,resource,access,format,"
                           " EXISTS(SELECT 1 FROM marker b WHERE b.resource=a.resource "
                           "AND b.owner!=a.owner AND (a.access!=0 OR b.access!=0 OR b.format!=1)) "
                           "FROM marker a WHERE owner=? ORDER BY resource", -1, &remote, NULL)) goto done;
    char owner[37] = "";
    Number generation = 0;
    int rc;
    while ((rc = sqlite3_step(local)) == SQLITE_ROW) {
        const char *key = text(local, 2);
        if (strcmp(text(local, 0), owner)) {
            uuid_t uuid;
            if (uuid_parse(text(local, 0), uuid) ||
                (*owner && sqlite3_step(remote) != SQLITE_DONE)) goto done;
            strlcpy(owner, text(local, 0), sizeof owner);
            generation = value(local, 1);
            if (sqlite3_reset(remote) || sqlite3_bind_text(remote, 1, owner, -1, SQLITE_TRANSIENT)) goto done;
        }
        if (!*owner || value(local, 1) != generation || strlen(key) != 64 ||
            strspn(key, "0123456789abcdef") != 64 ||
            sqlite3_step(remote) != SQLITE_ROW || value(remote, 0) != generation || value(remote, 4) ||
            strcmp(text(remote, 1), key) || value(remote, 2) != value(local, 3) || value(remote, 3) != 1 ||
            sqlite3_column_type(remote, 0) != SQLITE_INTEGER ||
            sqlite3_column_type(remote, 2) != SQLITE_INTEGER ||
            sqlite3_column_type(remote, 3) != SQLITE_INTEGER) goto done;
    }
    ok = rc == SQLITE_DONE && sqlite3_step(remote) == SQLITE_DONE;
done:
    sqlite3_finalize(remote);
    sqlite3_finalize(local);
    sqlite3_close(db);
    return ok;
}

// Collect unavailable keys in memory. Commit account and queue changes
// together only after the final permission check, outside Keychain calls.
static bool check_accounts(void) {
    if (!execute("CREATE TEMP TABLE unavailable_keys(id INTEGER PRIMARY KEY)")) return false;
    Number last = 0;
    while (true) {
        char query[180];
        snprintf(query, sizeof query, "SELECT coalesce(min(id),0) FROM accounts WHERE connected=1 AND id>%lld", last);
        last = scalar(query);
        if (last <= 0) return last == 0;
        if (!key_available(last)) {
            snprintf(query, sizeof query, "INSERT INTO unavailable_keys VALUES(%lld)", last);
            if (!execute(query)) return false;
        }
    }
}

bool reconcile(void) {
    // No effect adapter can attest the destination and result yet. A stored
    // receipt alone cannot authorize replay, even at the expected version.
    if (scalar("SELECT EXISTS(SELECT 1 FROM intents)") != 0) return false;
    if (scalar("SELECT count(*) FROM transfers d WHERE "
            "(name IS NULL AND EXISTS(SELECT 1 FROM segments WHERE transfer=d.id)) OR length>size") != 0 ||
        scalar("SELECT count(*) FROM jobs j JOIN destinations d ON d.id=j.destination "
               "WHERE j.state!='done' AND (j.profile_version!=d.version OR j.owner='')") != 0 ||
        scalar("SELECT count(*) FROM cleanup WHERE result IS NULL AND intent IS NOT NULL") != 0 ||
        !check_files(true) || !check_files(false) || !check_rights() || !check_accounts()) return false;

    // The lifetime flock fences the previous executor. Never advance the
    // independent generation of a durable reservation or unpause by recovery.
    if (!execute("BEGIN IMMEDIATE") ||
        scalar("SELECT count(*) FROM unauthorized u JOIN transfers t USING(id) WHERE t.state!='done' "
               "OR EXISTS(SELECT 1 FROM jobs j JOIN plans p ON p.id=j.plan JOIN artifacts a "
               "ON a.id=p.artifact WHERE a.transfer=t.id AND j.state!='done')") != 0) return false;
    return execute(
        "UPDATE accounts SET connected=0 WHERE id IN (SELECT id FROM unavailable_keys);"
        "DROP TABLE temp.unavailable_keys;"
        "UPDATE local_copies SET result='Periksa hasil setelah interupsi' WHERE result='Menyalin';"
        "UPDATE transfers SET state='waiting',reason='approval',version=version+1"
        " WHERE state IN ('queued','active') AND id IN (SELECT id FROM blocked_access);"
        "UPDATE transfers SET generation=generation+1 WHERE state IN ('queued','active');"
        "UPDATE transfers SET state='waiting', reason='login', version=version+1 "
        "WHERE state IN ('queued','active') AND account IN (SELECT id FROM accounts WHERE connected=0);"
        "UPDATE transfers SET state='queued', version=version+1 WHERE state='active';"
        "UPDATE jobs SET generation=generation+1, state='queued', lease_until=NULL, version=version+1 "
        "WHERE state IN ('queued','active'); COMMIT;");
}
