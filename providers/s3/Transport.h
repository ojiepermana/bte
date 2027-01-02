#include <stddef.h>
long s3_request(const char *url, const char *region, const char *user,
                const char *secret, const char *method, const char *headers,
                const void *body, size_t length, int output, size_t limit,
                char *response, size_t capacity);
