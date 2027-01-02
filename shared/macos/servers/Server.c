#include "Server.h"
#include <curl/curl.h>
#include <fcntl.h>
#include <stdio.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

_Static_assert(sizeof(curl_off_t) >= 8 && sizeof(off_t) >= 8, "64-bit offsets required");

typedef enum { PREFLIGHT, TRANSFER, VERIFY } Phase;

typedef struct {
    CURL *easy;
    BteJob *job;
    Phase phase;
    uint64_t cursor, end;
    time_t progress;
    char line[257];
    size_t length;
} Stream;

static bool supported(void) {
    const curl_version_info_data *v = curl_version_info(CURLVERSION_NOW);
    int required = CURL_VERSION_SSL | CURL_VERSION_LARGEFILE | CURL_VERSION_ASYNCHDNS;
    if (!v || v->version_num < 0x080e01 || (v->features & required) != required ||
        !v->libssh_version || strncmp(v->libssh_version, "libssh2/", 8)) return false;
    bool ftp = false, ftps = false, sftp = false;
    for (const char *const *p = v->protocols; *p; ++p) {
        ftp |= !strcmp(*p, "ftp");
        ftps |= !strcmp(*p, "ftps");
        sftp |= !strcmp(*p, "sftp");
    }
    return ftp && ftps && sftp;
}

const char *bte_server_init(void) {
    if (curl_global_init(CURL_GLOBAL_DEFAULT) != CURLE_OK) return NULL;
    if (supported()) return curl_version();
    curl_global_cleanup();
    return NULL;
}

static bool safe(const char *s, size_t n) {
    if (!n || n > 255 || s[0] == '-' || (s[0] == '.' &&
        (n == 1 || (n == 2 && s[1] == '.')))) return false;
    for (size_t i = 0; i < n; ++i) {
        unsigned char c = s[i];
        if (c < 32 || c == 127 || strchr("/\\;*?[]", c)) return false;
    }
    return true;
}

static bool regular(int fd, uint64_t size) {
    struct stat info;
    return !fstat(fd, &info) && S_ISREG(info.st_mode) && info.st_nlink == 1 && info.st_size >= 0 &&
           (uint64_t)info.st_size == size;
}

static bool allowed(const BteJob *j) {
    const BteProfile *p = j->profile;
    if (!p || !p->controlled || !p->id || !p->revision || !p->session || !p->port ||
        !p->host || !*p->host || strlen(p->host) > 253 ||
        p->host[strspn(p->host, "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.-")] ||
        !p->root || *p->root != '/' || strlen(p->root) > 1024 ||
        !j->user || !*j->user || !j->password || !*j->password ||
        strpbrk(j->user, "\r\n") || strpbrk(j->password, "\r\n") || !j->permit) return false;
    switch (p->protocol) {
        case BTE_FTP:
            if (!p->nonproduction || p->warned_revision != p->revision ||
                p->approved_revision != p->revision) return false;
            break;
        case BTE_SFTP:
            if (!p->ssh_sha256 || !*p->ssh_sha256) return false;
            break;
        case BTE_FTPS: break;
        default: return false;
    }
    if (j->action == BTE_LIST) return p->list && j->entry && j->incoming_limit;
    if (!p->read || !j->verify_cost || !j->name || !safe(j->name, strlen(j->name)) ||
        j->size > INT64_MAX || (j->offset && j->offset >= j->size)) return false;
    if (j->action == BTE_COMPARE)
        return !j->offset && regular(j->local_fd, j->size) && j->incoming_limit >= j->size;
    if (!j->exclusive_part || (j->probe && !p->test_write)) return false;
    if (j->offset && !j->probe && !(j->action == BTE_UPLOAD ? p->resume_write : p->resume_read))
        return false;
    if (j->action == BTE_UPLOAD)
        return p->write && regular(j->local_fd, j->size) &&
               j->outgoing_limit >= j->size - j->offset && j->incoming_limit >= j->size + j->offset;
    if (j->action != BTE_DOWNLOAD || !regular(j->local_fd, j->offset) ||
        (fcntl(j->local_fd, F_GETFL) & O_APPEND) ||
        (j->offset && !regular(j->snapshot_fd, j->size))) return false;
    uint64_t remaining = j->size - j->offset;
    if (j->incoming_limit < remaining) return false;
    uint64_t comparisons = j->offset ? 2 : 1;
    return (j->incoming_limit - remaining) / comparisons >= j->size;
}

static time_t now(void) {
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return t.tv_sec;
}

static bool permit(Stream *s, bool upload, size_t bytes) {
    BteJob *j = s->job;
    BteResult *r = &j->result;
    if (r->status != BTE_PENDING) return false;
    if (now() - s->progress >= 60) {
        r->status = BTE_IO_ERROR;
        return false;
    }
    uint64_t left = upload ? j->outgoing_limit - r->outgoing : j->incoming_limit - r->incoming;
    BteStatus decision = bytes > left ? BTE_HELD : j->permit(j->context, upload, bytes);
    if (decision != BTE_PENDING) {
        r->status = decision == BTE_CANCELLED ? BTE_CANCELLED : BTE_HELD;
        return false;
    }
    return true;
}

static int progress(void *data, curl_off_t total, curl_off_t in, curl_off_t size, curl_off_t out) {
    (void)total; (void)in; (void)size; (void)out;
    return !permit(data, false, 0);
}

static bool listing(Stream *s, const char *data, size_t bytes) {
    for (size_t i = 0; i < bytes; ++i) {
        if (data[i] != '\n') {
            if (!data[i] || s->length >= sizeof(s->line) - 1) return false;
            s->line[s->length++] = data[i];
            continue;
        }
        if (s->length && s->line[s->length - 1] == '\r') --s->length;
        s->line[s->length] = 0;
        if (strcmp(s->line, ".") && strcmp(s->line, "..") &&
            (!safe(s->line, s->length) || !s->job->entry(s->job->context, s->line))) return false;
        s->length = 0;
    }
    return true;
}

static bool equal(Stream *s, int fd, const char *data, size_t bytes) {
    char buffer[CURL_MAX_WRITE_SIZE];
    if (bytes > sizeof(buffer) || pread(fd, buffer, bytes, s->cursor) != (ssize_t)bytes) {
        s->job->result.status = BTE_IO_ERROR;
        return false;
    }
    if (!memcmp(buffer, data, bytes)) return true;
    s->job->result.status = BTE_MISMATCH;
    return false;
}

static size_t receive(char *data, size_t unit, size_t count, void *context) {
    Stream *s = context;
    BteJob *j = s->job;
    BteResult *r = &j->result;
    if (unit != 1 || count > CURL_MAX_WRITE_SIZE || !permit(s, false, count)) return CURL_WRITEFUNC_ERROR;
    r->incoming += count;
    if (j->action == BTE_LIST) {
        if (!listing(s, data, count)) return CURL_WRITEFUNC_ERROR;
    } else {
        if (count > s->end - s->cursor) {
            r->status = BTE_MISMATCH;
            return CURL_WRITEFUNC_ERROR;
        }
        if (s->phase == TRANSFER) {
            if (j->action != BTE_DOWNLOAD) return CURL_WRITEFUNC_ERROR;
            r->reconcile = true;
            if (pwrite(j->local_fd, data, count, s->cursor) != (ssize_t)count) return CURL_WRITEFUNC_ERROR;
            r->position += count;
        } else {
            size_t local = count;
            if (j->action == BTE_DOWNLOAD && j->offset) {
                // Match the entire frozen revision, including its unseen tail.
                if (!equal(s, j->snapshot_fd, data, count)) return CURL_WRITEFUNC_ERROR;
                if (s->phase == PREFLIGHT) {
                    uint64_t left = s->cursor < j->offset ? j->offset - s->cursor : 0;
                    if (left < local) local = left;
                }
            }
            if (local && !equal(s, j->local_fd, data, local)) return CURL_WRITEFUNC_ERROR;
            r->verified += count;
        }
        s->cursor += count;
    }
    if (count) s->progress = now();
    return count;
}

static size_t send_block(char *data, size_t unit, size_t count, void *context) {
    Stream *s = context;
    if (unit != 1 || count > 1024 * 1024) return CURL_READFUNC_ABORT;
    if (count > s->end - s->cursor) count = s->end - s->cursor;
    if (!count) return 0;
    if (!permit(s, true, count) ||
        pread(s->job->local_fd, data, count, s->cursor) != (ssize_t)count) return CURL_READFUNC_ABORT;
    s->cursor += count;
    s->job->result.position = s->cursor;
    s->job->result.outgoing += count;
    s->progress = now();
    return count;
}

static int seek_input(void *context, curl_off_t offset, int origin) {
    Stream *s = context;
    return origin == SEEK_SET && offset >= 0 && (uint64_t)offset == s->cursor ?
           CURL_SEEKFUNC_OK : CURL_SEEKFUNC_FAIL;
}

static bool address(CURL *easy, const BteJob *j, char *url, size_t capacity) {
    const BteProfile *p = j->profile;
    bool ssh = p->protocol == BTE_SFTP;
    int n = snprintf(url, capacity, "%s://%s:%u%s", ssh ? "sftp" : "ftp",
                     p->host, p->port, ssh ? "/" : "//");
    if (n < 0 || (size_t)n >= capacity) return false;
    size_t used = n;
    const char *start = p->root + 1;
    while (*start) {
        size_t length = strcspn(start, "/");
        if (!safe(start, length) || (length == 1 && *start == '~')) return false;
        char *part = curl_easy_escape(easy, start, (int)length);
        if (!part) return false;
        n = snprintf(url + used, capacity - used, "%s/", part);
        curl_free(part);
        if (n < 0 || (size_t)n >= capacity - used) return false;
        used += n;
        start += length;
        if (*start) ++start;
    }
    if (j->action == BTE_LIST) return true;
    char *name = curl_easy_escape(easy, j->name, 0);
    if (!name) return false;
    n = snprintf(url + used, capacity - used, "%s", name);
    curl_free(name);
    return n > 0 && (size_t)n < capacity - used;
}

static bool configure(Stream *s) {
    BteJob *j = s->job;
    const BteProfile *p = j->profile;
    CURL *e = s->easy;
    char url[4608];
    if (!address(e, j, url, sizeof(url))) return false;
#define SET(key, value) do { if (curl_easy_setopt(e, CURLOPT_##key, value) != CURLE_OK) return false; } while (0)
    SET(URL, url);
    SET(PROTOCOLS_STR, p->protocol == BTE_SFTP ? "sftp" : "ftp");
    SET(FOLLOWLOCATION, 0L);
    SET(PROXY, "");
    SET(FRESH_CONNECT, 1L);
    SET(FORBID_REUSE, 1L);
    SET(NOSIGNAL, 1L);
    SET(CONNECTTIMEOUT, 15L);
    SET(SERVER_RESPONSE_TIMEOUT, 60L);
    SET(LOW_SPEED_LIMIT, 1L);
    SET(LOW_SPEED_TIME, 60L);
    SET(USERNAME, j->user);
    SET(PASSWORD, j->password);
    SET(PRIVATE, s);
    SET(XFERINFODATA, s);
    SET(XFERINFOFUNCTION, progress);
    SET(NOPROGRESS, 0L);
    SET(WRITEDATA, s);
    SET(WRITEFUNCTION, receive);
    if (p->protocol == BTE_SFTP) {
        SET(SSH_AUTH_TYPES, (long)CURLSSH_AUTH_PASSWORD);
        SET(SSH_HOST_PUBLIC_KEY_SHA256, p->ssh_sha256);
    } else {
        SET(FTP_SKIP_PASV_IP, 1L);
        SET(TRANSFERTEXT, 0L);
        if (p->protocol == BTE_FTPS) {
            SET(USE_SSL, (long)CURLUSESSL_ALL);
            SET(FTPSSLAUTH, (long)CURLFTPAUTH_TLS);
            SET(SSL_VERIFYPEER, 1L);
            SET(SSL_VERIFYHOST, 2L);
            if (p->ca_file) SET(CAINFO, p->ca_file);
        }
    }
    if (j->action == BTE_LIST) {
        SET(DIRLISTONLY, 1L);
    } else if (s->phase == TRANSFER) {
        if (j->offset) SET(RESUME_FROM_LARGE, (curl_off_t)j->offset);
        if (j->action == BTE_UPLOAD) {
            SET(UPLOAD, 1L);
            SET(INFILESIZE_LARGE, (curl_off_t)j->size);
            SET(READDATA, s);
            SET(READFUNCTION, send_block);
            SET(SEEKDATA, s);
            SET(SEEKFUNCTION, seek_input);
        }
    }
#undef SET
    return true;
}

static bool start(CURLM *multi, Stream *s) {
    BteJob *j = s->job;
    s->cursor = s->phase == TRANSFER ? j->offset : 0;
    s->end = s->phase == PREFLIGHT && j->action == BTE_UPLOAD ? j->offset : j->size;
    s->progress = now();
    if (!permit(s, false, 0)) return false;
    s->easy = curl_easy_init();
    if (!s->easy || !configure(s) || curl_multi_add_handle(multi, s->easy) != CURLM_OK) {
        curl_easy_cleanup(s->easy);
        s->easy = NULL;
        j->result.status = BTE_HELD;
        return false;
    }
    if (j->action == BTE_UPLOAD && s->phase == TRANSFER) j->result.reconcile = true;
    return true;
}

static void cleanup(CURLM *multi, Stream *s) {
    curl_multi_remove_handle(multi, s->easy);
    curl_easy_cleanup(s->easy);
    s->easy = NULL;
}

static bool advance(CURLM *multi, Stream *s, CURLcode code) {
    BteJob *j = s->job;
    BteResult *r = &j->result;
    cleanup(multi, s);
    r->curl_error = code;
    if (!permit(s, false, 0)) return false;
    if (code != CURLE_OK || s->length) {
        r->status = BTE_IO_ERROR;
        return false;
    }
    if (j->action != BTE_LIST && (s->cursor != s->end ||
        !regular(j->local_fd, s->phase == PREFLIGHT && j->action == BTE_DOWNLOAD ?
                 j->offset : j->size))) {
        r->status = BTE_MISMATCH;
        return false;
    }
    if (j->action == BTE_LIST || s->phase == VERIFY) {
        r->status = BTE_COMPLETE;
        r->reconcile = false;
        return false;
    }
    if (j->action == BTE_DOWNLOAD && s->phase == TRANSFER && fsync(j->local_fd)) {
        r->status = BTE_IO_ERROR;
        return false;
    }
    s->phase = s->phase == PREFLIGHT ? TRANSFER : VERIFY;
    return start(multi, s);
}

bool bte_server_run(BteJob *jobs, size_t count) {
    if (!jobs || !count || count > 16 || !supported()) return false;
    CURLM *multi = curl_multi_init();
    if (!multi) return false;
    Stream streams[16] = {0};
    size_t active = 0;
    for (size_t i = 0; i < count; ++i) {
        BteJob *j = &jobs[i];
        j->result = (BteResult){.position = j->offset};
        if (!allowed(j)) {
            j->result.status = BTE_HELD;
            continue;
        }
        streams[i].job = j;
        streams[i].phase = j->action == BTE_COMPARE ? VERIFY : j->offset ? PREFLIGHT : TRANSFER;
        if (start(multi, &streams[i])) ++active;
    }
    int running, pending;
    while (active && curl_multi_perform(multi, &running) == CURLM_OK) {
        CURLMsg *message;
        while ((message = curl_multi_info_read(multi, &pending))) {
            Stream *s = NULL;
            if (message->msg != CURLMSG_DONE ||
                curl_easy_getinfo(message->easy_handle, CURLINFO_PRIVATE, &s) != CURLE_OK || !s)
                goto finished;
            if (!advance(multi, s, message->data.result)) --active;
        }
        if (active && curl_multi_poll(multi, NULL, 0, 100, NULL) != CURLM_OK) break;
    }
finished:
    for (size_t i = 0; i < count; ++i) {
        if (streams[i].easy) {
            cleanup(multi, &streams[i]);
            jobs[i].result.status = BTE_IO_ERROR;
        }
    }
    CURL **handles = curl_multi_get_handles(multi);
    bool drained = handles && !handles[0];
    curl_free(handles);
    return curl_multi_cleanup(multi) == CURLM_OK && !active && drained;
}
