// Deny the v2 DDL on the real SQLite connection, after preflight and backup.
#include <sqlite3.h>
#include <string.h>
static int refused;

static int authorize(void *ctx, int op, const char *name, const char *arg,
                     const char *db, const char *source) {
    if (op == SQLITE_CREATE_TABLE && name && !strcmp(name, "events")) {
        refused++;
        return SQLITE_DENY;
    }
    return SQLITE_OK;
}

static int open_fixture(const char *path, sqlite3 **db, int flags, const char *vfs) {
    int result = sqlite3_open_v2(path, db, flags, vfs);
    if (result == SQLITE_OK && !strcmp(path, "bdsm.sqlite"))
        return sqlite3_set_authorizer(*db, authorize, NULL);
    return result;
}
#define sqlite3_open_v2 open_fixture
#include "../../apps/bdsm/store.c"
#include "../../apps/bdsm/worker.c"

// The fixture must stop before reconciliation.
bool reconcile(void) { abort(); }

int main(void) {
    umask(0077);
    if (bdsm_restore(0) != 0 || refused != 1 || !sqlite3_get_autocommit(store)) return 1;
    if (scalar("PRAGMA user_version") != 1 || execute("DELETE FROM history")) return 2;
    return sqlite3_close(store);
}
