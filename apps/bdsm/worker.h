#ifndef BDSM_WORKER_H
#define BDSM_WORKER_H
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
// fetch uses a JSON object (<=16384 bytes after LF) on stdin with url,
// folder, name, tag, category, priority, http consent and optional duplicate
// ID. reveal ID selects an existing history result in Finder.
// save wire format "1 save ID\n" followed by raw bytes before shutdown.
//   1 ok pid=... mode=ready background=0 login=0 id=0 state=empty
//        version=0 progress=0 history=0 ...   (one line, exit 0)
//   1 ok access=temporary|keychain|revoked  (account commands only)
//   1 error CODE                            (exit 1)
// status, preview, quit remain available with mode=recovery. Errors include
// incompatible, invalid, unavailable, recovery, missing, login-required.
// BDSM_TEST_ROOT is an existing private directory. It contains worker.lock,
// worker.sock, bdsm.sqlite, work/<name>, shared/rights.sqlite (format 006),
// LaunchAgents/org.blood.bdsm.plist, bdsm.v1.sqlite, recovery.pending.
// Test profiles never touch a login keychain. BDSM_TEST_STOP=marker,
// migration, commit or transaction raises SIGSTOP at each durability boundary
// (transaction = before COMMIT of pause/resume). Version 1 lacks events.
enum action {
    INVALID, STATUS, PAUSE_JOB, RESUME_JOB, BACKGROUND, LOGIN, PREVIEW,
    CLEAR, SAVE, ACCESS, DISCONNECT, QUIT, OPEN_WINDOW, CLOSE_WINDOW, NEXT_JOB, FETCH, REVEAL, CONTROL, SITE
};
typedef long long Number;
extern bool testing;
extern char executable[];
const char *change(enum action op, Number id, const void *secret, size_t size);
extern sqlite3 *store;
bool execute(const char *sql);
Number scalar(const char *sql);
int start_store(bool login);
bool reconcile(void);
struct stat;
bool protects_work(Number download, const char *path, const struct stat *opened);
bool protects_sources(Number artifact, Number download, const char *path, const struct stat *opened);
bool preference(bool login, bool value);
bool key_available(Number account);
const char *account_action(enum action op, Number account, const void *secret, size_t size);
void test_stop(const char *stage);
bool check_rights(void);
bool matches(int fd, Number start, Number length, const char *expected);
bool ranges(int fd, Number download, Number length, Number progress);
bool recover_public(void);
const char *start_public(const void *payload, size_t size, Number *id);
// control ID receives JSON on stdin with action, version and optional url/http.
const char *control_public(Number id, const void *payload, size_t size);
int send_control(Number id, const void *payload, size_t size);
// control 0 configures the queue. A zero poll delay means no pending work.
int pump_public(void);
bool public_live(Number id);
const char *job_command(enum action command, Number id);
void stop_public(void);
bool reveal_public(Number id);
int send_public(const void *payload, size_t size);
bool pump_site(void);
void site_command(const void *data, size_t size, char *reply, size_t capacity);
const char *send_site(const void *data, size_t size);
#endif
