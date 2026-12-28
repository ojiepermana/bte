// Only the kernel identity source is simulated. No change to the process UID.
#include <unistd.h>
static int identity(int fd, uid_t *uid, gid_t *gid) {
    *uid = geteuid() + (fd == 1);
    *gid = getegid();
    return fd < 0 ? -1 : 0;
}
#define getpeereid identity
#include "../../apps/btfs/worker.c"

int main(void) {
    return !same_user(0) || same_user(1) || same_user(-1);
}
