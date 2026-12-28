#include <stdint.h>
#include <stdio.h>
#include <unistd.h>

extern int32_t probe_progress(uint32_t, uint8_t, uint8_t, uint32_t);

int32_t probe_read(uint64_t offset, uint32_t cancel) {
    FILE *file = tmpfile();
    if (!file) return -1;
    int fd = fileno(file);
    int32_t status = -1;
    unsigned reads = 0, callbacks = 0;
    if (offset != 4294967313ULL ||
        pwrite(fd, "WXYZ", 4, 17) != 4 ||
        pwrite(fd, "ABCD", 4, 4294967313LL) != 4) goto cleanup;

    // No pointer escapes this stack frame. Cancellation is synchronous.
    for (unsigned i = 0; i < 2; ++i) {
        uint8_t chunk[2];
        if (pread(fd, chunk, sizeof chunk, (off_t)offset + 2*i) != 2) goto cleanup;
        ++reads;
        status = probe_progress(i, chunk[0], chunk[1], cancel);
        ++callbacks;
        if (status != 0) break;
    }
cleanup:
    if (fclose(file) != 0) status = -1;
    printf("offset=%llu reads=%u callbacks=%u status=%d\n",
           (unsigned long long)offset, reads, callbacks, status);
    return reads == (cancel ? 1u : 2u) && reads == callbacks ? status : -1;
}
