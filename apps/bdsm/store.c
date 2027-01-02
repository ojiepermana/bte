#include "worker.h"
#include "schema.h"
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

sqlite3 *store;
static const char *pending = "recovery.pending";
static const char *backup = "bdsm.v1.sqlite";

bool execute(const char *sql) {
    return sqlite3_exec(store, sql, NULL, NULL, NULL) == SQLITE_OK;
}

static Number integer(sqlite3 *db, const char *sql) {
    sqlite3_stmt *s = NULL;
    Number value = -1;
    if (sqlite3_prepare_v2(db, sql, -1, &s, NULL) == SQLITE_OK && sqlite3_step(s) == SQLITE_ROW &&
        sqlite3_column_type(s, 0) == SQLITE_INTEGER) value = sqlite3_column_int64(s, 0);
    sqlite3_finalize(s);
    return value;
}

Number scalar(const char *sql) { return integer(store, sql); }

static bool healthy(sqlite3 *db) {
    return integer(db, "SELECT count(*)=1 AND min(integrity_check)='ok' FROM pragma_integrity_check") == 1 &&
        integer(db, "SELECT count(*) FROM pragma_foreign_key_check") == 0;
}

// Compare the catalog with a pristine copy before trusting table names,
// constraints or triggers. Reject foreign objects even at a known version.
static bool compatible(sqlite3 *db, int version) {
    sqlite3 *model = NULL;
    sqlite3_stmt *source = NULL, *expected = NULL;
    const char *catalog = "SELECT sql FROM sqlite_schema WHERE sql IS NOT NULL ORDER BY type,name";
    bool ok = false;
    if (sqlite3_open(":memory:", &model) || sqlite3_exec(model, schema1, NULL, NULL, NULL) ||
        (version >= 2 && sqlite3_exec(model, schema2, NULL, NULL, NULL)) ||
        (version >= 3 && sqlite3_exec(model, schema3, NULL, NULL, NULL)) ||
        (version >= 4 && sqlite3_exec(model, schema4, NULL, NULL, NULL)) ||
        (version == 5 && sqlite3_exec(model, schema5, NULL, NULL, NULL)) ||
        sqlite3_prepare_v2(model, catalog, -1, &expected, NULL) ||
        sqlite3_prepare_v2(db, catalog, -1, &source, NULL)) goto out;
    int rc;
    while ((rc = sqlite3_step(expected)) == SQLITE_ROW) {
        if (sqlite3_step(source) != SQLITE_ROW ||
            strcmp((const char *)sqlite3_column_text(source, 0),
                   (const char *)sqlite3_column_text(expected, 0))) goto out;
    }
    ok = rc == SQLITE_DONE && sqlite3_step(source) == SQLITE_DONE &&
         integer(db, "SELECT count(*) FROM settings") == 1 && healthy(db);
out:
    sqlite3_finalize(source);
    sqlite3_finalize(expected);
    sqlite3_close(model);
    return ok;
}

static bool private_file(const char *path) {
    struct stat st;
    if (lstat(path, &st)) return errno == ENOENT;
    return S_ISREG(st.st_mode) && st.st_uid == geteuid() && st.st_nlink == 1 && !(st.st_mode & 0077);
}

static bool sync_item(const char *path) {
    int fd = open(path, O_RDONLY | O_NOFOLLOW);
    if (fd < 0) return false;
    bool ok = fsync(fd) == 0;
    close(fd);
    return ok;
}

// A retry can find the old copy after a crash between rename and marker
// creation. A different v1 database must never inherit that copy.
static bool same_backup(void) {
    char attach[128];
    snprintf(attach, sizeof attach, "ATTACH DATABASE '%s' AS original", backup);
    if (!execute(attach)) return false;
    sqlite3_stmt *tables = NULL;
    int rc = sqlite3_prepare_v2(store, "SELECT name FROM main.sqlite_schema WHERE type='table'",
                                -1, &tables, NULL);
    if (rc == SQLITE_OK) {
        while ((rc = sqlite3_step(tables)) == SQLITE_ROW) {
            // Both catalogs have already matched the compiled schema.
            const char *name = (const char *)sqlite3_column_text(tables, 0);
            char sql[512];
            snprintf(sql, sizeof sql,
                     "SELECT NOT EXISTS(SELECT * FROM main.%s EXCEPT SELECT * FROM original.%s)"
                     " AND NOT EXISTS(SELECT * FROM original.%s EXCEPT SELECT * FROM main.%s)",
                     name, name, name, name);
            if (scalar(sql) != 1) break;
        }
    }
    sqlite3_finalize(tables);
    return execute("DETACH DATABASE original") && rc == SQLITE_DONE;
}

static bool protect_version(int from, bool retry) {
    sqlite3 *copy = NULL;
    bool exists = access(backup, F_OK) == 0;
    const char *temporary = "migration.tmp";
    if (!exists && (retry || !private_file(temporary) ||
                    (unlink(temporary) && errno != ENOENT))) return false;
    int flags = SQLITE_OPEN_NOFOLLOW | (exists ? SQLITE_OPEN_READONLY :
                                         SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE);
    bool ok = sqlite3_open_v2(exists ? backup : temporary, &copy, flags, NULL) == SQLITE_OK;
    if (ok && !exists) {
        sqlite3_backup *task = sqlite3_backup_init(copy, "main", store, "main");
        ok = task && sqlite3_backup_step(task, -1) == SQLITE_DONE;
        if (sqlite3_backup_finish(task) != SQLITE_OK) ok = false;
        // A detached backup must remain readable without any WAL sidecars.
        if (ok) ok = sqlite3_exec(copy, "PRAGMA journal_mode=DELETE", NULL, NULL, NULL) == SQLITE_OK;
    }
    ok = ok && integer(copy, "PRAGMA user_version") == from && compatible(copy, from);
    if (sqlite3_close(copy) || !ok) return false;
    if (exists && scalar("PRAGMA user_version") == from && !same_backup()) return false;
    if (!exists && (!sync_item(temporary) || renamex_np(temporary, backup, RENAME_EXCL))) return false;
    if (!retry) {
        int fd = open(pending, O_CREAT | O_EXCL | O_WRONLY | O_NOFOLLOW, 0600);
        if (fd < 0) return false;
        close(fd);
    }
    return sync_item(pending) && sync_item(".");
}

int start_store(bool login) {
    const char *files[] = { "bdsm.sqlite", "bdsm.sqlite-wal", "bdsm.sqlite-shm",
        "bdsm.sqlite-journal", pending, backup, "bdsm.v2.sqlite", "upgrade.pending", "bdsm.v2.sqlite-wal",
        "bdsm.v2.sqlite-shm", "bdsm.v2.sqlite-journal", "bdsm.v1.sqlite-wal", "bdsm.v1.sqlite-shm", "bdsm.v1.sqlite-journal",
        "site.pending", "bdsm.v4.sqlite", "bdsm.v4.sqlite-wal", "bdsm.v4.sqlite-shm", "bdsm.v4.sqlite-journal",
        "queue.pending", "bdsm.v3.sqlite", "bdsm.v3.sqlite-wal", "bdsm.v3.sqlite-shm", "bdsm.v3.sqlite-journal",
        "migration.tmp-wal", "migration.tmp-shm", "migration.tmp-journal", NULL };
    for (int i = 0; files[i]; i++) if (!private_file(files[i])) return 0;
    bool guarded = access(pending, F_OK) == 0;
    bool fresh = access("bdsm.sqlite", F_OK) != 0;
    bool upgrading = access("upgrade.pending", F_OK) == 0;
    bool scheduling = access("queue.pending", F_OK) == 0;
    bool site = access("site.pending", F_OK) == 0;
    if (fresh && (site || !access("bdsm.v4.sqlite", F_OK) || scheduling || !access("bdsm.v3.sqlite", F_OK) || upgrading || !access("bdsm.v2.sqlite", F_OK) || login || guarded || !access(backup, F_OK))) return login ? -1 : 0;
    int flags = SQLITE_OPEN_NOFOLLOW | SQLITE_OPEN_READWRITE | (fresh ? SQLITE_OPEN_CREATE : 0);
    if (sqlite3_open_v2("bdsm.sqlite", &store, flags, NULL) ||
        !execute("PRAGMA trusted_schema=OFF; PRAGMA temp_store=MEMORY; PRAGMA foreign_keys=ON;")) return 0;
    Number version = scalar("PRAGMA user_version");
    if (!fresh && ((version < 1 || version > 5) || !compatible(store, (int)version))) return 0;
    if ((site && version < 4) || (version == 5 && !site && (scheduling || upgrading || guarded))) return 0;
    if ((version >= 4 && !scheduling && (guarded || upgrading)) || (version < 3 && scheduling)) return 0;
    if (login && scalar("SELECT login FROM settings") != 1) return -1;
    struct stat st;
    if ((mkdir("work", 0700) && errno != EEXIST) || lstat("work", &st) ||
        !S_ISDIR(st.st_mode) || st.st_uid != geteuid() || (st.st_mode & 0077)) return 0;
    if (!execute("PRAGMA journal_mode=WAL; PRAGMA synchronous=FULL;"
                 "PRAGMA wal_autocheckpoint=256; PRAGMA journal_size_limit=1048576;") ||
        scalar("SELECT journal_mode='wal' FROM pragma_journal_mode") != 1 ||
        scalar("PRAGMA foreign_keys") != 1 || scalar("PRAGMA synchronous") != 2 ||
        scalar("PRAGMA wal_autocheckpoint") != 256 ||
        scalar("PRAGMA journal_size_limit") != 1048576) return 0;
    if (fresh) {
        if (!execute("BEGIN IMMEDIATE") || !execute(schema1) || !execute(schema2) || !execute(schema3) ||
            !execute(schema4) || !execute(schema5) || !execute("COMMIT"))
            return 0;
    } else if (version == 1 || guarded) {
        if ((version >= 3 && !upgrading) || (version == 1 && upgrading) || !protect_version(1, guarded)) return 0;
        guarded = true;
        test_stop("marker");
        if (version == 1) {
            if (!execute("BEGIN IMMEDIATE") || !execute(schema2)) return 0;
            test_stop("migration");
            if (!execute("COMMIT")) return 0;
            test_stop("commit");
        }
    }
    if (guarded && version < 3 && !compatible(store, 2)) return 0;
    pending = "upgrade.pending";
    backup = "bdsm.v2.sqlite";
    if (!fresh && (version <= 2 || upgrading)) {
        if (!protect_version(2, upgrading)) return 0;
        upgrading = true;
        test_stop("upgrade");
        if (version <= 2 && (!execute("BEGIN IMMEDIATE") || !execute(schema3) ||
                             !execute("COMMIT"))) return 0;
    }
    pending = "queue.pending";
    backup = "bdsm.v3.sqlite";
    if (!fresh && (version < 4 || scheduling)) {
        if ((version < 4 && !compatible(store, 3)) || !protect_version(3, scheduling)) return 0;
        scheduling = true;
        test_stop("queue");
        if (version < 4 && (!execute("BEGIN IMMEDIATE") || !execute(schema4) || !execute("COMMIT"))) return 0;
    }
    pending = "site.pending";
    backup = "bdsm.v4.sqlite";
    if (!fresh && (version < 5 || site)) {
        if ((version < 5 && !compatible(store, 4)) || !protect_version(4, site)) return 0;
        site = true;
        test_stop("site-marker");
        if (version < 5 && (!execute("BEGIN IMMEDIATE") || !execute(schema5) || !execute("COMMIT"))) return 0;
        test_stop("site-commit");
    }
    if (!compatible(store, 5) || !reconcile()) return 0;
    if (guarded && (unlink("recovery.pending") || !sync_item("."))) return 0;
    if (upgrading && (unlink("upgrade.pending") || !sync_item("."))) return 0;
    if (scheduling && (unlink("queue.pending") || !sync_item("."))) return 0;
    if (site && (unlink(pending) || !sync_item("."))) return 0;
    return 1;
}

static bool update_state(Number id, bool pause) {
    char sql[400];
    snprintf(sql, sizeof sql, "UPDATE downloads SET state='%s',version=version+1,reason=%s "
        "WHERE id=%lld AND state IN(%s)", pause ? "paused" : "queued", pause ? "'manual'" : "NULL",
        id, pause ? "'queued','active'" : "'paused'");
    if (!execute("BEGIN IMMEDIATE") || !execute(sql)) return false;
    test_stop("transaction");
    return execute("COMMIT");
}

const char *change(enum action op, Number id, const void *secret, size_t size) {
    switch (op) {
        case PAUSE_JOB:
        case RESUME_JOB: {
            char query[256];
            snprintf(query, sizeof query, "SELECT CASE WHEN state IN('waiting','done') THEN -2 "
                "ELSE coalesce(account,0) END FROM downloads WHERE id=%lld", id);
            Number account = scalar(query);
            if (account < 0) return "missing";
            if (op == RESUME_JOB) {
                snprintf(query, sizeof query, "SELECT count(*) FROM public_files WHERE download=%lld", id);
                if (scalar(query) && !public_live(id)) return "missing";
            }
            if (op == RESUME_JOB && account && !key_available(account)) return "login-required";
            return update_state(id, op == PAUSE_JOB) ? NULL : "save-failed";
        }
        case LOGIN:
        case BACKGROUND:
            return preference(op == LOGIN, id) ? NULL : "save-failed";
        case CLEAR:
            return execute("DELETE FROM history") ? NULL : "save-failed";
        case SAVE:
        case ACCESS:
        case DISCONNECT:
            return account_action(op, id, secret, size);
        default:
            return "invalid";
    }
}
