#include <sqlite3.h>
#include <stdint.h>
#include <stdio.h>

// Return the previous marker, zero for a new store, or -1 on failure.
int32_t probe_note(const char *path, int32_t seed) {
    sqlite3 *db = NULL;
    sqlite3_stmt *stmt = NULL;
    int32_t value = -1;
    if (sqlite3_open_v2(path, &db, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE |
                        SQLITE_OPEN_NOFOLLOW, NULL) != SQLITE_OK) goto done;
    if (sqlite3_exec(db, "BEGIN IMMEDIATE; CREATE TABLE IF NOT EXISTS note("
                     "id INTEGER PRIMARY KEY CHECK(id=1), marker INTEGER NOT NULL "
                     "CHECK(marker BETWEEN 1 AND 2147483647))", NULL, NULL, NULL)
        != SQLITE_OK) goto done;
    if (sqlite3_prepare_v2(db, "SELECT marker FROM note WHERE id=1", -1, &stmt, NULL)
        != SQLITE_OK) goto done;
    int rc = sqlite3_step(stmt);
    if (rc == SQLITE_ROW) {
        if (sqlite3_column_type(stmt, 0) != SQLITE_INTEGER ||
            sqlite3_column_int64(stmt, 0) < 1 ||
            sqlite3_column_int64(stmt, 0) > INT32_MAX) {
            fprintf(stderr, "SQLite: invalid marker\n");
            sqlite3_finalize(stmt);
            sqlite3_close(db);
            return -1;
        }
        value = sqlite3_column_int(stmt, 0);
    } else if (rc == SQLITE_DONE) {
        sqlite3_finalize(stmt);
        stmt = NULL;
        if (sqlite3_prepare_v2(db, "INSERT INTO note VALUES(1,?)", -1, &stmt, NULL)
            != SQLITE_OK || sqlite3_bind_int(stmt, 1, seed) != SQLITE_OK ||
            sqlite3_step(stmt) != SQLITE_DONE) goto done;
        value = 0;
    }
    sqlite3_finalize(stmt);
    stmt = NULL;
    if (value >= 0 && sqlite3_exec(db, "COMMIT", NULL, NULL, NULL) != SQLITE_OK)
        value = -1;
done:
    if (value < 0) fprintf(stderr, "SQLite: %s\n", sqlite3_errmsg(db));
    sqlite3_finalize(stmt);
    sqlite3_close(db);
    return value;
}
