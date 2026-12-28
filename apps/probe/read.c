#include <fcntl.h>
#include <stdlib.h>
#include <sys/stat.h>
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

extern int32_t probe_contract(uint64_t, uint64_t, uint64_t, uint64_t);

int32_t probe_alias(void) {
    char directory[] = "/tmp/bte-probe.XXXXXX";
    if (!mkdtemp(directory)) return -1;
    int dir = open(directory, O_RDONLY | O_DIRECTORY);
    int32_t result = -1;
    if (dir >= 0) {
        int fd = openat(dir, "source", O_CREAT | O_EXCL | O_RDWR, 0600);
        struct stat source, alias;
        if (fd >= 0 && write(fd, "ABCD", 4) == 4 &&
            linkat(dir, "source", dir, "alias", 0) == 0 &&
            fstat(fd, &source) == 0 && fstatat(dir, "alias", &alias, 0) == 0) {
            result = probe_contract(source.st_dev, source.st_ino, alias.st_ino, source.st_size);
        }
        if (fd >= 0) close(fd);
        unlinkat(dir, "alias", 0);
        unlinkat(dir, "source", 0);
        close(dir);
    }
    if (rmdir(directory) != 0) return -1;
    return result;
}
