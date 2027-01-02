#include <stdint.h>
#include <stddef.h>

uint32_t gcs_crc32c(uint32_t previous, const void *bytes, size_t length);
long gcs_request(const char *url, const char *method, const char *headers,
                 const void *body, size_t length, int fd, size_t limit,
                 char *response, size_t capacity);
