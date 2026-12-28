#include "worker.h"
#include <crt_externs.h>
#include <errno.h>
#include <fcntl.h>
#include <mach-o/dyld.h>
#include <limits.h>
#include <poll.h>
#include <pwd.h>
#include <signal.h>
#include <spawn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/file.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/un.h>
#include <time.h>
#include <unistd.h>

bool testing;
static int lock_fd = -1, listener = -1, peer = -1;
char executable[PATH_MAX];
static const struct sockaddr_un endpoint = { .sun_family = AF_UNIX, .sun_path = "worker.sock" };

static bool directory(const char *path, bool create) {
    if (create && mkdir(path, 0700) && errno != EEXIST) return false;
    struct stat st;
    return !lstat(path, &st) && S_ISDIR(st.st_mode) && st.st_uid == geteuid() &&
           !(st.st_mode & 0077) && chdir(path) == 0;
}

int32_t btfs_role(void) {
    int argc = *_NSGetArgc();
    char **argv = *_NSGetArgv();
    if (argc == 1 && getenv("BTFS_DEMO") && !strcmp(getenv("BTFS_DEMO"), "1")) return 4;
    umask(0077);
    signal(SIGPIPE, SIG_IGN);
    uint32_t capacity = sizeof executable;
    char binary[PATH_MAX];
    if (_NSGetExecutablePath(binary, &capacity) || !realpath(binary, executable)) return -1;
    const char *root = getenv("BTFS_TEST_ROOT");
    testing = root != NULL;
    if (testing) {
        if (*root != '/' || !directory(root, false)) return -1;
    } else {
        struct passwd *user = getpwuid(geteuid());
        if (!user || chdir(user->pw_dir) || chdir("Library/Application Support") ||
            !directory("org.blood.btfs", true)) return -1;
    }
    if (argc == 1) return 5;
    if (argc == 2 && !strcmp(argv[1], "--worker")) return 1;
    if (argc == 2 && !strcmp(argv[1], "--login")) return 2;
    return 3;
}

int32_t btfs_listen(void) {
    lock_fd = open("worker.lock", O_CLOEXEC | O_NOFOLLOW | O_CREAT | O_RDWR, 0600);
    struct stat st;
    if (lock_fd < 0 || fstat(lock_fd, &st) || !S_ISREG(st.st_mode) || st.st_nlink != 1 ||
        st.st_uid != geteuid() || (st.st_mode & 0077)) return -1;
    if (flock(lock_fd, LOCK_EX | LOCK_NB)) return errno == EWOULDBLOCK ? 0 : -1;
    if (!lstat(endpoint.sun_path, &st) &&
        (!S_ISSOCK(st.st_mode) || st.st_uid != geteuid() || unlink(endpoint.sun_path))) return -1;
    listener = socket(AF_UNIX, SOCK_STREAM, 0);
    // Bind first, but do not queue abandoned open requests during restore.
    if (listener < 0 || bind(listener, (const void *)&endpoint, sizeof endpoint) ||
        chmod(endpoint.sun_path, 0600)) return -1;
    pid_t previous;
    if (pread(lock_fd, &previous, sizeof previous, 0) == sizeof previous &&
        previous == getpid() && ftruncate(lock_fd, 0)) return -1;
    return 1;
}

static const char *const verbs[] = {
    "", "status", "pause", "resume", "background", "login", "preview",
    "clear", "save", "access", "disconnect", "quit", "open", "close", "next"
};
static struct {
    char frame[65536];
    Number id;
    char *secret;
    size_t size;
} request;

void test_stop(const char *stage) {
    const char *wanted = getenv("BTFS_TEST_STOP");
    if (testing && wanted && !strcmp(stage, wanted)) raise(SIGSTOP);
}

// One bounded exchange, including time spent waiting for the last byte.
static Number millis(void) {
    return clock_gettime_nsec_np(CLOCK_MONOTONIC) / 1000000;
}

static bool same_user(int fd) {
    uid_t uid;
    gid_t gid;
    return getpeereid(fd, &uid, &gid) == 0 && uid == geteuid();
}

static int read_frame(int fd, char *buffer, size_t capacity, Number deadline) {
    struct pollfd p = { .fd = fd, .events = POLLIN };
    size_t used = 0;
    while (used < capacity) {
        Number left = deadline - millis();
        if (left <= 0 || poll(&p, 1, (int)left) <= 0) break;
        ssize_t n = recv(fd, buffer + used, capacity - used, 0);
        if (n < 0) break;
        if (!n) {
            buffer[used] = 0;
            return (int)used;
        }
        used += n;
    }
    return -1;
}

static enum action parse(int n) {
    if (n < 3) return INVALID;
    char *frame = request.frame;
    char *end = memchr(frame, '\n', n);
    if (!end || end - frame > 48 || memchr(frame, 0, end - frame) || frame[1] != ' ') return INVALID;
    *end = 0;
    request.size = n - (end + 1 - frame);
    request.secret = end + 1;
    char *arg = strchr(frame + 2, ' ');
    if (arg) *arg++ = 0;
    enum action op = STATUS;
    while (op <= NEXT_JOB && strcmp(frame + 2, verbs[op])) op++;
    if (op > NEXT_JOB || request.size > 1024 || (op == SAVE) != (request.size != 0)) return INVALID;
    bool option = op == BACKGROUND || op == LOGIN;
    bool required = option || op == PAUSE_JOB || op == RESUME_JOB || op == SAVE ||
                    op == ACCESS || op == DISCONNECT || op == NEXT_JOB;
    if ((arg != NULL) != required && op != STATUS) return INVALID;
    if (arg) {
        if (!*arg || strspn(arg, "0123456789") != strlen(arg) || (*arg == '0' && arg[1])) return INVALID;
        errno = 0;
        request.id = strtoll(arg, NULL, 10);
        if (errno || (option ? request.id > 1 : request.id < 1)) return INVALID;
    }
    return op;
}

static bool respond(const char *body) {
    size_t length = strlen(body);
    bool sent = send(peer, body, length, MSG_DONTWAIT) == (ssize_t)length;
    close(peer);
    peer = -1;
    memset_s(&request, sizeof request, 0, sizeof request);
    return sent;
}

int32_t btfs_receive(void) {
    if (copy_busy()) {
        // Allow the native fixture to exercise tab closure between blocks.
        if (!testing || access("hold-copy", F_OK)) copy_step();
        else usleep(5000);
        struct pollfd event = { .fd = listener, .events = POLLIN };
        if (poll(&event, 1, 0) == 0) return 0;
    }
    peer = accept(listener, NULL, NULL);
    if (peer < 0) return errno == EINTR ? 0 : -1;
    if (!same_user(peer)) {
        respond("1 error denied\n");
        return 0;
    }
    int n = read_frame(peer, request.frame, sizeof request.frame, millis() + 1000);
    if (n > 9 && !memcmp(request.frame, "1 panels\n", 9)) {
        request.size = n - 9;
        return PANEL_REQUEST;
    }
    enum action op = parse(n);
    if (op == INVALID) respond("1 error invalid\n");
    else if (request.frame[0] != '1') respond("1 error incompatible\n");
    else return op;
    return 0;
}

static bool spawn_worker(void) {
    posix_spawn_file_actions_t files;
    posix_spawnattr_t attr;
    if (posix_spawn_file_actions_init(&files) || posix_spawnattr_init(&attr)) return false;
    char *args[] = { executable, "--worker", NULL };
    pid_t child;
    bool ok = !posix_spawnattr_setflags(&attr, POSIX_SPAWN_CLOEXEC_DEFAULT | POSIX_SPAWN_SETSID) &&
        !posix_spawn_file_actions_addopen(&files, 0, "/dev/null", O_RDONLY, 0) &&
        !posix_spawn_file_actions_addopen(&files, 1, "/dev/null", O_WRONLY, 0) &&
        !posix_spawn_file_actions_adddup2(&files, 1, 2) &&
        !posix_spawn(&child, executable, &files, &attr, args, *_NSGetEnviron());
    posix_spawn_file_actions_destroy(&files);
    posix_spawnattr_destroy(&attr);
    return ok;
}

// Autostart only before sending the first request. An uncertain reply is
// never retried, and a live UI never starts a new worker after global quit.
static int connect_worker(bool start, bool opening) {
    Number deadline = millis() + 5000;
    bool spawned = false;
    for (;;) {
        int fd = socket(AF_UNIX, SOCK_STREAM, 0);
        if (fd < 0) return -1;
        if (!connect(fd, (const void *)&endpoint, sizeof endpoint)) {
            if (same_user(fd)) return fd;
            close(fd);
            return -1;
        }
        int error = errno;
        close(fd);
        if (!start || (error != ENOENT && error != ECONNREFUSED)) return -1;
        if (opening && error == ECONNREFUSED) {
            int lock = open("worker.lock", O_RDONLY | O_NOFOLLOW | O_NONBLOCK);
            if (lock >= 0) {
                bool restoring = flock(lock, LOCK_SH | LOCK_NB) && errno == EWOULDBLOCK;
                close(lock);
                if (restoring) return -2;
            }
        }
        if (millis() >= deadline) return -1;
        if (!spawned) {
            spawned = spawn_worker();
            if (!spawned) return -1;
        }
        usleep(20000);
    }
}

static Number fields[10];

// Only a successful global quit writes this worker PID. A lost status reply,
// a stopped process or a crash cannot stand in for a request to close the UI.
static bool quit_requested(void) {
    int lock = open("worker.lock", O_RDONLY | O_NOFOLLOW | O_NONBLOCK);
    if (lock < 0) return false;
    pid_t pid;
    bool quit = pread(lock, &pid, sizeof pid, 0) == sizeof pid && pid == fields[0];
    close(lock);
    return quit;
}

static void format_snapshot(char *reply, size_t capacity, const Number *values, const char *state) {
    snprintf(reply, capacity, "1 ok pid=%lld mode=%s background=%lld login=%lld id=%lld state=%s "
             "version=%lld progress=%lld history=%lld transfers=%lld bte=1 telemetry=0\n",
             values[0], values[8] ? "recovery" : "ready", values[1], values[2], values[3],
             state, values[4], values[5], values[6], values[7]);
}

int64_t btfs_field(int32_t index) {
    return index >= 0 && index < 10 ? fields[index] : -1;
}

static const char *const access_replies[] = {
    "1 ok access=temporary\n", "1 ok access=keychain\n", "1 ok access=revoked\n"
};

static bool current_writer(int fd) {
    pid_t pid = 0;
    socklen_t length = sizeof pid;
    return !getsockopt(fd, SOL_LOCAL, LOCAL_PEERPID, &pid, &length) &&
           length == sizeof pid && pid > 0 && pid == fields[0];
}

static int exchange(int n, bool cli, int command) {
    char reply[512];
    if (!cli && fields[0] && quit_requested()) return 12;
    int fd = connect_worker(command == OPEN_WINDOW || (cli && command != QUIT),
                            !cli && command == OPEN_WINDOW);
    // A new writer may now own the same socket path. Check this connection
    // before sending even a quit request from the previous window session.
    if (fd >= 0 && !cli && command != OPEN_WINDOW && !current_writer(fd)) {
        close(fd);
        fd = -1;
    }
    int size = -1;
    if (fd >= 0) {
        if (send(fd, request.frame, n, MSG_DONTWAIT) == n && !shutdown(fd, SHUT_WR))
            size = read_frame(fd, reply, sizeof reply, millis() + (!cli && command == STATUS ? 1000 : 5000));
        close(fd);
    }
    memset_s(&request, sizeof request, 0, sizeof request);
    if (!cli && fields[0] && quit_requested()) return 12;
    if (fd == -2) return 13;
    if (size < 3) strcpy(reply, "1 error unavailable\n");
    else if (reply[0] != '1' || reply[1] != ' ') strcpy(reply, "1 error incompatible\n");
    else if ((int)strlen(reply) != size) strcpy(reply, "1 error invalid\n");
    if (command == SAVE || command == ACCESS || command == DISCONNECT) {
        for (int i = 0; i < 3; i++) {
            if ((i == 2) != (command == DISCONNECT) || strcmp(reply, access_replies[i])) continue;
            if (cli) fputs(access_replies[i], stdout);
            return 0;
        }
    }
    char mode[16], state[16];
    Number values[10];
    if (sscanf(reply, "1 ok pid=%lld mode=%15s background=%lld login=%lld id=%lld state=%15s "
                      "version=%lld progress=%lld history=%lld transfers=%lld",
               values, mode, values + 1, values + 2, values + 3, state,
               values + 4, values + 5, values + 6, values + 7) == 10) {
        values[8] = strcmp(mode, "ready") != 0;
        const char *states[] = {"empty", "queued", "active", "paused", "waiting", "done"};
        for (int i = 0; i < 6; ++i) {
            if (strcmp(state, states[i])) continue;
            values[9] = i;
            char allowed[512];
            format_snapshot(allowed, sizeof allowed, values, states[i]);
            if (strcmp(allowed, reply)) break;
            if (!cli && command != OPEN_WINDOW && fields[0] && fields[0] != values[0]) return 1;
            memcpy(fields, values, sizeof fields);
            if (cli) fputs(allowed, stdout);
            return 0;
        }
    }
    const char *errors[] = { "", "unavailable", "incompatible", "invalid", "recovery",
        "missing", "login-required", "save-failed", "confirm", "revoke-failed", "denied", "approval-required" };
    for (int i = 1; i < (int)(sizeof errors / sizeof *errors); ++i) {
        char allowed[64];
        snprintf(allowed, sizeof allowed, "1 error %s\n", errors[i]);
        if (!strcmp(reply, allowed)) {
            if (cli) fputs(allowed, stdout);
            return i;
        }
    }
    if (cli) puts("1 error invalid");
    return 3;
}

int32_t btfs_client(int32_t command, int64_t id) {
    bool cli = command == 0;
    int n;
    if (cli) {
        char **argv = *_NSGetArgv();
        int argc = *_NSGetArgc();
        if (argc > 3 || strncmp(argv[1], "--", 2) || strpbrk(argv[1], " \n") ||
            (argc == 3 && strpbrk(argv[2], " \n"))) goto invalid;
        n = snprintf(request.frame, 64, "1 %s%s%s\n", argv[1] + 2, argc == 3 ? " " : "", argc == 3 ? argv[2] : "");
        if (n < 0 || n >= 64) goto invalid;
        if (!strcmp(argv[1], "--save")) {
            if (isatty(0)) goto invalid;
            size_t size = fread(request.frame + n, 1, 1025, stdin);
            if (!size || size > 1024 || ferror(stdin)) goto invalid;
            n += size;
        }
        char copy[64];
        size_t header = strchr(request.frame, '\n') + 1 - request.frame;
        memcpy(copy, request.frame, header);
        command = parse(n);
        if (!command) goto invalid;
        memcpy(request.frame, copy, header);
    } else {
        if (command < STATUS || command > NEXT_JOB) return 3;
        n = id < 0 ? snprintf(request.frame, 64, "1 %s\n", verbs[command])
                   : snprintf(request.frame, 64, "1 %s %lld\n", verbs[command], id);
    }
    return exchange(n, cli, command);
invalid:
    memset_s(&request, sizeof request, 0, sizeof request);
    puts("1 error invalid");
    return 3;
}

int32_t btfs_restore(int32_t login) {
    int result = start_store(login != 0);
    if (!result && store) {
        if (!sqlite3_get_autocommit(store)) execute("ROLLBACK");
        execute("PRAGMA query_only=ON");
    }
    if (login && result != 1) return -1;
    if (listener >= 0 && listen(listener, 32)) return -1;
    return result;
}

// A dead window is discarded on the next open/close. The PID comes from
// the local socket, so a client cannot close a sibling by supplying an ID.
static pid_t *window_slot;
static pid_t window_value;

static const char *window_action(enum action op, bool background) {
    static pid_t windows[64];
    pid_t pid;
    socklen_t n = sizeof pid;
    if (getsockopt(peer, SOL_LOCAL, LOCAL_PEERPID, &pid, &n) || pid <= 0) return "denied";
    int count = 0, match = -1, free_slot = -1;
    for (int i = 0; i < 64; ++i) {
        if (windows[i] && kill(windows[i], 0) && errno == ESRCH) windows[i] = 0;
        if (!windows[i]) free_slot = i;
        else if (windows[i] == pid) match = i;
        else ++count;
    }
    if (op == OPEN_WINDOW) {
        if (match < 0 && free_slot < 0) return "unavailable";
        window_slot = &windows[match < 0 ? free_slot : match];
        window_value = pid;
    } else {
        if (match < 0) return "missing";
        if (!background && !count) return "confirm";
        window_slot = &windows[match];
        window_value = 0;
    }
    return NULL;
}

static const char *snapshot(enum action op, bool ready, char *reply, size_t capacity) {
    Number id = 0, version = 0, progress = 0, background = 0, login = 0, history = 0, transfers = 0;
    const char *state = "empty";
    if (ready) {
        background = scalar("SELECT background FROM settings");
        login = scalar("SELECT login FROM settings");
        history = scalar("SELECT count(*) FROM history");
        transfers = scalar("SELECT count(*) FROM transfers");
        if (background < 0 || login < 0 || history < 0 || transfers < 0) return "save-failed";
        if (op == NEXT_JOB) {
            char query[128];
            snprintf(query, sizeof query, "SELECT min(id) FROM transfers WHERE id>%lld", request.id);
            id = scalar(query);
        } else if (op == STATUS || op == PAUSE_JOB || op == RESUME_JOB) id = request.id;
        if (id <= 0 && transfers) id = scalar("SELECT min(id) FROM transfers");
        if (id) {
            sqlite3_stmt *s = NULL;
            const char *query = "SELECT version,progress,state FROM transfers WHERE id=?";
            if (sqlite3_prepare_v2(store, query, -1, &s, NULL)) return "save-failed";
            sqlite3_bind_int64(s, 1, id);
            int rc = sqlite3_step(s);
            if (rc == SQLITE_ROW) {
                version = sqlite3_column_int64(s, 0);
                progress = sqlite3_column_int64(s, 1);
                const char *states[] = { "active", "paused", "queued", "waiting", "done" };
                for (int i = 0; i < 5; ++i)
                    if (!strcmp((const char *)sqlite3_column_text(s, 2), states[i])) state = states[i];
            }
            sqlite3_finalize(s);
            if (rc != SQLITE_ROW) return rc == SQLITE_DONE ? "missing" : "save-failed";
        }
    }
    if (op == OPEN_WINDOW || op == CLOSE_WINDOW) {
        const char *error = window_action(op, background != 0);
        if (error) return error;
    }
    Number values[] = { getpid(), background, login, id, version, progress, history, transfers, !ready };
    format_snapshot(reply, capacity, values, state);
    return NULL;
}

int32_t btfs_reply(int32_t command, int32_t ready) {
    if (command == PANEL_REQUEST) {
        char *json = ready ? panel_request(request.frame + 9, request.size) : NULL;
        respond(json ? json : "{}");
        free(json);
        return 0;
    }
    char reply[512];
    const char *error = NULL;
    if (command != STATUS && command != NEXT_JOB && command != PREVIEW && command != QUIT &&
        command != OPEN_WINDOW && command != CLOSE_WINDOW) {
        error = ready ? change(command, request.id, request.secret, request.size) : "recovery";
    }
    if (command == QUIT && copy_busy()) error = "confirm";
    if (!error && ready && command == QUIT &&
        sqlite3_wal_checkpoint_v2(store, NULL, SQLITE_CHECKPOINT_PASSIVE, NULL, NULL)) error = "save-failed";
    if (!error && (command == SAVE || command == ACCESS || command == DISCONNECT)) {
        char query[128];
        snprintf(query, sizeof query, "SELECT connected FROM accounts WHERE id=%lld", request.id);
        Number persisted = scalar(query);
        if (persisted < 0 || persisted > 1) error = "save-failed";
        else strcpy(reply, access_replies[command == DISCONNECT ? 2 : persisted]);
    } else if (!error) error = snapshot(command, ready != 0, reply, sizeof reply);
    if (!error && command == QUIT) {
        pid_t pid = getpid();
        if (pwrite(lock_fd, &pid, sizeof pid, 0) != sizeof pid) error = "save-failed";
    }
    if (error) snprintf(reply, sizeof reply, "1 error %s\n", error);
    bool hold = error && !strcmp(error, "save-failed");
    if (hold && !sqlite3_get_autocommit(store)) execute("ROLLBACK");
    if (!error && command == QUIT) {
        close(listener);
        listener = -1;
        unlink(endpoint.sun_path);
    }
    // An open or close whose client already timed out must not change
    // which window receives the last-window confirmation.
    if (respond(reply) && !error && window_slot) *window_slot = window_value;
    window_slot = NULL;
    if (hold) return -1;
    return !error && command == QUIT;
}

int32_t btfs_stop(void) {
    if (listener >= 0) {
        close(listener);
        unlink(endpoint.sun_path);
    }
    int result = sqlite3_close(store);
    close(lock_fd);
    return result;
}

int panel_exchange(const void *bytes, size_t size, char *output) {
    if (quit_requested()) return -12;
    if (size > 65525) return -1;
    int fd = connect_worker(false, false);
    if (fd < 0) return -1;
    if (!current_writer(fd)) {
        close(fd);
        return quit_requested() ? -12 : -2;
    }
    struct timeval timeout = { .tv_sec = 2 };
    setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &timeout, sizeof timeout);
    int n = -1;
    if (send(fd, "1 panels\n", 9, 0) == 9 && send(fd, bytes, size, 0) == (ssize_t)size &&
        !shutdown(fd, SHUT_WR)) n = read_frame(fd, output, 65536, millis() + 3000);
    close(fd);
    return quit_requested() ? -12 : n;
}
