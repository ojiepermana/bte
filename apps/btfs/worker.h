#ifndef BTFS_WORKER_H
#define BTFS_WORKER_H
#include <stddef.h>
#include <stdint.h>
#include <stdbool.h>
#include <sqlite3.h>

// No arguments opens Blood UI. --worker runs in foreground, --login checks
// opt-in before serving, --COMMAND [N] is a one-shot IPC client (autostart
// except --quit). Positive decimal IDs only. --save reads 1..1024 opaque
// bytes on stdin, never argv. One ASCII request per worker.sock connection,
// ending in LF + shutdown(SHUT_WR). Example "1 pause 7\n". One LF response.
//   status [ID], pause ID, resume ID, background 0|1, login 0|1,
//   preview, clear, save ACCOUNT, access ACCOUNT, disconnect ACCOUNT, quit
//   open, close and next ID are window commands.
// save wire format "1 save ID\n" followed by raw bytes before shutdown.
//   1 ok pid=... mode=ready background=0 login=0 id=0 state=empty
//        version=0 progress=0 history=0 ...   (one line, exit 0)
//   1 ok access=temporary|keychain|revoked  (account commands only)
//   1 error CODE                            (exit 1)
// status, preview, quit remain available with mode=recovery. Errors include
// incompatible, invalid, unavailable, recovery, missing, login-required, approval-required.
// BTFS_TEST_ROOT is an existing private directory. It contains worker.lock,
// worker.sock, btfs.sqlite, staging/<name>, shared/rights.sqlite (format 006),
// LaunchAgents/org.blood.btfs.plist, btfs.v1.sqlite, recovery.pending.
// Test profiles never touch a login keychain. BTFS_TEST_STOP=marker,
// migration, commit or transaction raises SIGSTOP at each durability boundary
// (transaction = before COMMIT of pause/resume). Version 1 lacks events.
enum action {
    INVALID, STATUS, PAUSE_JOB, RESUME_JOB, BACKGROUND, LOGIN, PREVIEW,
    CLEAR, SAVE, ACCESS, DISCONNECT, QUIT, OPEN_WINDOW, CLOSE_WINDOW, NEXT_JOB, PANEL_REQUEST
};
typedef long long Number;
// UI only. "1 panels\n" followed by bounded JSON, never echoed to CLI.
int panel_exchange(const void *bytes, size_t size, char *output);
char *panel_request(const char *bytes, size_t size);
bool copy_busy(void);
void copy_step(void);
extern bool testing;
extern char executable[];
const char *change(enum action op, Number id, const void *secret, size_t size);
extern sqlite3 *store;
bool execute(const char *sql);
Number scalar(const char *sql);
int start_store(bool login);
bool reconcile(void);
struct stat;
bool protects_work(Number transfer, const char *path, const struct stat *opened);
bool protects_sources(Number artifact, Number transfer, const char *path, const struct stat *opened);
bool preference(bool login, bool value);
bool key_available(Number account);
const char *account_action(enum action op, Number account, const void *secret, size_t size);
void test_stop(const char *stage);
#endif
