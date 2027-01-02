#include "Server.h"
#include <curl/curl.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

typedef struct {
    BteJob *peer;
    uint64_t transferred;
    size_t entries;
    bool overlap, interrupt, returned;
} Evidence;

static BteStatus permit(void *data, bool upload, size_t bytes) {
    (void)upload;
    Evidence *e = data;
    if (e->returned) abort();
    if (e->interrupt && e->transferred >= 262144) return BTE_HELD;
    if (e->peer && e->transferred >= 65536 && e->peer->result.status == BTE_PENDING &&
        e->peer->result.position > 0) {
        e->overlap = true;
        return BTE_CANCELLED;
    }
    e->transferred += bytes;
    return BTE_PENDING;
}

static bool entry(void *data, const char *name) {
    Evidence *e = data;
    if (e->returned) abort();
    if (!strcmp(name, "part.bin")) ++e->entries;
    return true;
}

static uint64_t number(const char *s) {
    return strtoull(s, NULL, 10);
}

int main(int argc, char **argv) {
    if (argc != 7) return 2;
    const char *build = bte_server_init();
    if (!build) return 3;
    const char *mode = argv[6];
    BteProfile profile = {
        .protocol = (BteProtocol)number(argv[1]), .host = "127.0.0.1",
        .port = (uint16_t)number(argv[2]), .root = "/data",
        .id = 1, .revision = 7, .session = 9, .controlled = true,
        .list = true, .read = true, .write = true, .test_write = true,
        .nonproduction = true, .warned_revision = 7, .approved_revision = 7,
        .ca_file = "trusted.pem", .ssh_sha256 = getenv("TEST_PIN")
    };
    if (!strcmp(mode, "production")) profile.nonproduction = false;
    if (!strcmp(mode, "unwarned")) profile.warned_revision = 0;
    if (!strcmp(mode, "stale")) profile.approved_revision = 6;
    if (!strcmp(mode, "untrusted")) profile.ca_file = "foreign.pem";
    if (!strcmp(mode, "unsafe")) profile.controlled = false;
    if (!strcmp(mode, "missing")) profile.ssh_sha256 = NULL;
    if (!strcmp(mode, "denied")) profile.test_write = false;
    if (!strcmp(mode, "readonly")) {
        profile.write = false;
        profile.test_write = false;
    }
    if (!strcmp(mode, "root")) profile.root = "/data/../data";
    int source = open("source", O_RDONLY);
    int part = open("part", O_RDWR);
    int peer = open("peer", O_RDWR);
    if (source < 0 || part < 0 || peer < 0) return 4;
    Evidence evidence[2] = {0};
    BteAction action = (BteAction)number(argv[3]);
    evidence[0].interrupt = !strcmp(mode, "interrupt");
    if (!strcmp(mode, "unknown")) {
        profile.resume_read = action == BTE_UPLOAD;
        profile.resume_write = action == BTE_DOWNLOAD;
    }
    if (!strcmp(mode, "tested")) {
        profile.resume_read = action == BTE_DOWNLOAD;
        profile.resume_write = action == BTE_UPLOAD;
    }
    BteJob jobs[2] = {{
        .profile = &profile, .user = "synthetic", .password = getenv("TEST_PASSWORD"),
        .action = action, .name = !strcmp(mode, "traversal") ? "../part.bin" : "part.bin",
        .local_fd = action == BTE_DOWNLOAD ? part : source,
        .snapshot_fd = !strcmp(mode, "nosnapshot") ? -1 : source,
        .size = number(argv[4]), .offset = number(argv[5]),
        .incoming_limit = !strcmp(mode, "budget") ? 1 : UINT64_MAX,
        .outgoing_limit = UINT64_MAX, .verify_cost = true,
        .exclusive_part = strcmp(mode, "unowned") != 0,
        .probe = strcmp(mode, "unknown") && strcmp(mode, "tested"),
        .context = &evidence[0], .permit = permit, .entry = entry
    }};
    bool idle = !strcmp(mode, "idle");
    bool parallel = idle || !strcmp(mode, "parallel");
    if (parallel) {
        jobs[1] = jobs[0];
        jobs[1].context = &evidence[1];
        jobs[1].name = "peer.bin";
        if (action == BTE_DOWNLOAD) jobs[1].local_fd = peer;
        if (!idle) evidence[1].peer = &jobs[0];
    }
    if (!bte_server_run(jobs, parallel ? 2 : 1)) return 5;
    evidence[0].returned = evidence[1].returned = true;
    curl_global_cleanup();
    close(peer);
    close(part);
    close(source);
    for (int i = 0; i <= (int)parallel; ++i) {
        BteResult r = jobs[i].result;
        printf("%d %d %d %llu %llu %llu %llu %zu %d\n", r.status, r.curl_error, r.reconcile,
               r.incoming, r.outgoing, r.verified, r.position, evidence[i].entries, evidence[i].overlap);
    }
    return 0;
}
