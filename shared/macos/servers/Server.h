#ifndef BTE_SERVER_H
#define BTE_SERVER_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

typedef enum { BTE_FTP = 1, BTE_FTPS, BTE_SFTP } BteProtocol;
typedef enum { BTE_LIST = 1, BTE_DOWNLOAD, BTE_UPLOAD, BTE_COMPARE } BteAction;
typedef enum {
    BTE_PENDING, BTE_COMPLETE, BTE_HELD, BTE_CANCELLED, BTE_MISMATCH, BTE_IO_ERROR
} BteStatus;

typedef struct {
    BteProtocol protocol;
    const char *host, *root; // DNS or IPv4, absolute server directory
    uint16_t port;
    uint64_t id, revision, session;
    bool list, read, write, test_write;
    bool resume_read, resume_write; // Measured on this session, revision and build.
    bool controlled; // Host attests a confined, link-free, stable tree.
    bool nonproduction;
    uint64_t warned_revision, approved_revision;
    const char *ca_file; // NULL uses the TLS backend's trust store.
    const char *ssh_sha256; // Trusted base64 SHA256, without "SHA256:".
} BteProfile;

typedef struct {
    BteStatus status;
    int curl_error;
    bool reconcile; // May have mutated a part. Never retry blindly.
    uint64_t incoming, outgoing, verified, position;
} BteResult;

typedef struct {
    // Borrowed until run returns. Keep the profile and reservations frozen.
    const BteProfile *profile;
    const char *user, *password, *name;
    BteAction action;
    int local_fd;    // regular, private part on download, frozen source otherwise
    int snapshot_fd; // immutable original required to resume a download
    uint64_t size, offset, incoming_limit, outgoing_limit;
    bool exclusive_part; // fresh unique name or journal-owned partial, held throughout
    bool verify_cost, probe;
    void *context;
    // Check 0005 owner, generation, session, stability, cancellation and budget.
    // Debit the requested payload bytes before accepting each block. A poll has
    // zero bytes. Return PENDING to continue, CANCELLED or HELD to stop.
    BteStatus (*permit)(void *, bool upload, size_t bytes);
    // Entries remain provisional until COMPLETE. Name valid only during call.
    bool (*entry)(void *, const char *);
    BteResult result;
} BteJob;

// Initialize once at worker startup. NULL means required backend unavailable.
// Call curl_global_cleanup once after all workers stop.
const char *bte_server_init(void);
// Synchronous multi batch (1..16 independent leases). No outstanding handles
// or callbacks after return. A completed transfer proves only this session.
bool bte_server_run(BteJob *jobs, size_t count);

#endif
