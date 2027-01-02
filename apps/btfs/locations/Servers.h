#ifndef BTFS_LOCATIONS_SERVERS_H
#define BTFS_LOCATIONS_SERVERS_H
#include "../../../shared/macos/servers/Server.h"
#include <string.h>

// The qualification worker pins one account and one direction per batch.
// The underlying adapter owns callbacks, resume proof and wire verification.
typedef struct {
    BteProtocol protocol;
    uint64_t account, revision, session;
    BteAction action;
    const char *user;
} BtfsServerLease;

static inline bool btfs_server_batch(BtfsServerLease lease, BteJob *jobs, size_t count) {
    if (!jobs || !count || count > 16 || !lease.user || !*lease.user ||
        !lease.account || !lease.revision || !lease.session) return false;
    for (size_t i = 0; i < count; i++) {
        const BteProfile *p = jobs[i].profile;
        if (!p || !p->nonproduction || !p->host || strcmp(p->host, "127.0.0.1") ||
            p->protocol != lease.protocol || p->id != lease.account || p->revision != lease.revision ||
            p->session != lease.session || jobs[i].action != lease.action ||
            !jobs[i].user || strcmp(jobs[i].user, lease.user)) {
            for (size_t n = 0; n < count; n++) jobs[n].result = (BteResult){.status = BTE_HELD};
            return true;
        }
    }
    return bte_server_run(jobs, count);
}
#endif
