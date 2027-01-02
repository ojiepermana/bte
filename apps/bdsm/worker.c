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

int32_t bdsm_role(void) {
    int argc = *_NSGetArgc();
    char **argv = *_NSGetArgv();
    if (argc == 1 && getenv("BDSM_DEMO") && !strcmp(getenv("BDSM_DEMO"), "1")) return 4;
    umask(0077);
    signal(SIGPIPE, SIG_IGN);
    uint32_t capacity = sizeof executable;
    char binary[PATH_MAX];
    if (_NSGetExecutablePath(binary, &capacity) || !realpath(binary, executable)) return -1;
    const char *root = getenv("BDSM_TEST_ROOT");
    testing = root != NULL;
    if (testing) {
        if (*root != '/' || !directory(root, false)) return -1;
    } else {
        struct passwd *user = getpwuid(geteuid());
        if (!user || chdir(user->pw_dir) || chdir("Library/Application Support") ||
            !directory("org.blood.bdsm", true)) return -1;
    }
    if (argc == 1) return 5;
    if (argc == 2 && !strcmp(argv[1], "--worker")) return 1;
    if (argc == 2 && !strcmp(argv[1], "--login")) return 2;
    return 3;
}

int32_t bdsm_listen(void) {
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
    "clear", "save", "access", "disconnect", "quit", "open", "close", "next", "fetch", "reveal", "control", "site"
};
static struct {
    char frame[16448];
    Number id;
    char *secret;
    size_t size;
} request;

void test_stop(const char *stage) {
    const char *wanted = getenv("BDSM_TEST_STOP");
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
    while (op <= SITE && strcmp(frame + 2, verbs[op])) op++;
    if (op > SITE || request.size > (op == FETCH || op == CONTROL || op == SITE ? 16384 : 1024) || (op == SAVE || op == FETCH || op == CONTROL || op == SITE) != (request.size != 0)) return INVALID;
    bool option = op == BACKGROUND || op == LOGIN;
    bool required = option || op == PAUSE_JOB || op == RESUME_JOB || op == SAVE ||
                    op == ACCESS || op == DISCONNECT || op == NEXT_JOB || op == REVEAL || op == CONTROL;
    if ((arg != NULL) != required && op != STATUS) return INVALID;
    if (arg) {
        if (!*arg || strspn(arg, "0123456789") != strlen(arg) || (*arg == '0' && arg[1])) return INVALID;
        errno = 0;
        request.id = strtoll(arg, NULL, 10);
        if (errno || (option ? request.id > 1 : (op != CONTROL && request.id < 1))) return INVALID;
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

int32_t bdsm_receive(void) {
    bool pending = pump_site();
    int delay = pump_public();
    if (pending && (!delay || delay > 10)) delay = 10;
    if (delay) {
        struct pollfd p = { .fd = listener, .events = POLLIN };
        if (poll(&p, 1, delay) <= 0) return 0;
    }
    peer = accept(listener, NULL, NULL);
    if (peer < 0) return errno == EINTR ? 0 : -1;
    if (!same_user(peer)) {
        respond("1 error denied\n");
        return 0;
    }
    int n = read_frame(peer, request.frame, sizeof request.frame, millis() + 1000);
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

static Number fields[11];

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
             "version=%lld progress=%lld history=%lld downloads=%lld bte=1 telemetry=0 proof=%lld\n",
             values[0], values[8] ? "recovery" : "ready", values[1], values[2], values[3],
             state, values[4], values[5], values[6], values[7], values[10]);
}

int64_t bdsm_field(int32_t index) {
    return index >= 0 && index < 11 ? fields[index] : -1;
}

static const char *const access_replies[] = {
    "1 ok access=temporary\n", "1 ok access=keychain\n", "1 ok access=revoked\n"
};

static char site_result[32768];

static int exchange(int n, bool cli, int command) {
    char reply[32768];
    if (!cli && fields[0] && quit_requested()) return 12;
    int fd = connect_worker(command == OPEN_WINDOW || (cli && command != QUIT),
                            !cli && command == OPEN_WINDOW);
    int size = -1;
    if (fd >= 0) {
        if (send(fd, request.frame, n, MSG_DONTWAIT) == n && !shutdown(fd, SHUT_WR))
            size = read_frame(fd, reply, sizeof reply, millis() + (!cli && command == STATUS ? 1000 : 5000));
        close(fd);
    }
    memset_s(&request, sizeof request, 0, sizeof request);
    if (!cli && fields[0] && quit_requested()) return 12;
    if (fd == -2) return 11;
    if (size < 3) strcpy(reply, "1 error unavailable\n");
    else if (reply[0] != '1' || reply[1] != ' ') strcpy(reply, "1 error incompatible\n");
    else if ((int)strlen(reply) != size) strcpy(reply, "1 error invalid\n");
    if (command == SITE && !strncmp(reply, "1 ok {", 6)) {
        if (cli) fputs(reply, stdout);
        else strcpy(site_result, reply + 5);
        return 0;
    }
    if (command == SAVE || command == ACCESS || command == DISCONNECT) {
        for (int i = 0; i < 3; i++) {
            if ((i == 2) != (command == DISCONNECT) || strcmp(reply, access_replies[i])) continue;
            if (cli) fputs(access_replies[i], stdout);
            return 0;
        }
    }
    char mode[16], state[16];
    Number values[11] = {0};
    if (sscanf(reply, "1 ok pid=%lld mode=%15s background=%lld login=%lld id=%lld state=%15s "
                      "version=%lld progress=%lld history=%lld downloads=%lld bte=1 telemetry=0 proof=%lld",
               values, mode, values + 1, values + 2, values + 3, state,
               values + 4, values + 5, values + 6, values + 7, values + 10) == 11) {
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
    Number duplicate = 0;
    if (command == FETCH && sscanf(reply, "1 error duplicate %lld", &duplicate) == 1 && duplicate > 0) {
        fields[3] = duplicate;
        if (cli) printf("1 error duplicate %lld\n", duplicate);
        return 13;
    }
    const char *errors[] = { "", "unavailable", "incompatible", "invalid", "recovery",
        "missing", "login-required", "save-failed", "confirm", "revoke-failed", "denied", "", "", "duplicate", "insecure", "folder", "occupied", "stale", "state", "fresh", "cleanup" };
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

const char *send_site(const void *data, size_t size) {
    if (!size || size > 16384) return NULL;
    memcpy(request.frame, "1 site\n", 7);
    memcpy(request.frame + 7, data, size);
    return exchange(7 + size, false, SITE) ? NULL : site_result;
}

int send_control(Number id, const void *payload, size_t size) {
    if (!size || size > 16384) return 3;
    int n = snprintf(request.frame, 64, "1 control %lld\n", id);
    memcpy(request.frame + n, payload, size);
    return exchange(n + size, false, CONTROL);
}

int send_public(const void *payload, size_t size) {
    if (!size || size > 16384) return 3;
    int n = snprintf(request.frame, 64, "1 fetch\n");
    memcpy(request.frame + n, payload, size);
    return exchange(n + size, false, FETCH);
}

int32_t bdsm_client(int32_t command, int64_t id) {
    bool cli = command == 0;
    int n;
    if (cli) {
        char **argv = *_NSGetArgv();
        int argc = *_NSGetArgc();
        if (argc > 3 || strncmp(argv[1], "--", 2) || strpbrk(argv[1], " \n") ||
            (argc == 3 && strpbrk(argv[2], " \n"))) goto invalid;
        n = snprintf(request.frame, 64, "1 %s%s%s\n", argv[1] + 2, argc == 3 ? " " : "", argc == 3 ? argv[2] : "");
        if (n < 0 || n >= 64) goto invalid;
        if (!strcmp(argv[1], "--save") || !strcmp(argv[1], "--fetch") || !strcmp(argv[1], "--control") || !strcmp(argv[1], "--site")) {
            size_t limit = !strcmp(argv[1], "--save") ? 1024 : 16384;
            if (isatty(0)) goto invalid;
            size_t size = fread(request.frame + n, 1, limit + 1, stdin);
            if (!size || size > limit || ferror(stdin)) goto invalid;
            n += size;
        }
        char copy[64];
        size_t header = strchr(request.frame, '\n') + 1 - request.frame;
        memcpy(copy, request.frame, header);
        command = parse(n);
        if (!command) goto invalid;
        memcpy(request.frame, copy, header);
    } else {
        if (command < STATUS || command > REVEAL) return 3;
        n = id < 0 ? snprintf(request.frame, 64, "1 %s\n", verbs[command])
                   : snprintf(request.frame, 64, "1 %s %lld\n", verbs[command], id);
    }
    return exchange(n, cli, command);
invalid:
    memset_s(&request, sizeof request, 0, sizeof request);
    puts("1 error invalid");
    return 3;
}

int32_t bdsm_restore(int32_t login) {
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
    Number id = 0, version = 0, progress = 0, background = 0, login = 0, history = 0, downloads = 0;
    Number proof = 0;
    const char *state = "empty";
    if (ready) {
        background = scalar("SELECT background FROM settings");
        login = scalar("SELECT login FROM settings");
        history = scalar("SELECT count(*) FROM history");
        downloads = scalar("SELECT count(*) FROM downloads");
        if (background < 0 || login < 0 || history < 0 || downloads < 0) return "save-failed";
        if (op == NEXT_JOB) {
            char query[128];
            snprintf(query, sizeof query, "SELECT min(id) FROM downloads WHERE id>%lld", request.id);
            id = scalar(query);
        } else if (op == STATUS || op == CONTROL || op == FETCH || op == REVEAL || op == PAUSE_JOB || op == RESUME_JOB) id = request.id;
        if (id <= 0 && downloads) id = scalar("SELECT min(id) FROM downloads");
        if (id) {
            sqlite3_stmt *s = NULL;
            const char *query = "SELECT version,progress,state,coalesce((SELECT 1+(publisher IS NOT NULL OR EXISTS(SELECT 1 FROM dropbox_files WHERE download=p.download)) "
                "FROM public_files p JOIN artifacts a ON a.download=p.download JOIN history h ON h.path=a.path "
                "WHERE p.download=downloads.id),0),reason,EXISTS(SELECT 1 FROM public_files WHERE download=downloads.id) "
                "FROM downloads WHERE id=?";
            if (sqlite3_prepare_v2(store, query, -1, &s, NULL)) return "save-failed";
            sqlite3_bind_int64(s, 1, id);
            int rc = sqlite3_step(s);
            if (rc == SQLITE_ROW) {
                version = sqlite3_column_int64(s, 0);
                progress = sqlite3_column_int64(s, 1);
                proof = sqlite3_column_int64(s, 3);
                if (sqlite3_column_int(s, 5) && !public_live(id)) {
                    const char *reason = (const char *)sqlite3_column_text(s, 4);
                    const char *phase = (const char *)sqlite3_column_text(s, 2);
                    if (!strcmp(phase, "paused")) proof = 3;
                    if (!strcmp(phase, "waiting")) proof = reason && !strcmp(reason, "slot") ? 4 :
                        reason && !strcmp(reason, "response") ? 5 : 6;
                    if (reason && !strcmp(reason, "exhausted")) proof = 9;
                    if (reason && (!strcmp(reason, "login") || !strcmp(reason, "denied"))) proof = 10;
                    if (reason && !strcmp(reason, "cancelled")) proof = 7;
                    if (reason && !strcmp(reason, "discarding")) proof = 8;
                }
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
    Number values[] = { getpid(), background, login, id, version, progress, history, downloads, !ready, 0, proof };
    format_snapshot(reply, capacity, values, state);
    return NULL;
}

int32_t bdsm_reply(int32_t command, int32_t ready) {
    char reply[32768];
    const char *error = NULL;
    if (command != STATUS && command != NEXT_JOB && command != PREVIEW && command != QUIT &&
        command != OPEN_WINDOW && command != CLOSE_WINDOW) {
        if (!ready) error = "recovery";
        else if (command == SITE) {
            site_command(request.secret, request.size, reply, sizeof reply);
            respond(reply);
            return 0;
        } else if (command == FETCH) {
            error = start_public(request.secret, request.size, &request.id);
            if (error && !strcmp(error, "duplicate")) {
                snprintf(reply, sizeof reply, "1 error duplicate %lld\n", request.id);
                respond(reply);
                return 0;
            }
        } else if (command == CONTROL) {
            error = control_public(request.id, request.secret, request.size);
        } else if (command == REVEAL) {
            if (!reveal_public(request.id)) error = "missing";
        } else if (command == PAUSE_JOB || command == RESUME_JOB) {
            error = job_command(command, request.id);
        } else {
            if (command == SAVE || command == DISCONNECT || command == ACCESS) {
                char sql[128];
                snprintf(sql, sizeof sql, "SELECT count(*) FROM dropbox_accounts WHERE account=%lld", request.id);
                if (scalar(sql) != 0) error = "invalid";
            }
            if (!error) error = change(command, request.id, request.secret, request.size);
        }
    }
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

int32_t bdsm_stop(void) {
    if (listener >= 0) {
        close(listener);
        unlink(endpoint.sun_path);
    }
    stop_public();
    int result = sqlite3_close(store);
    close(lock_fd);
    return result;
}
