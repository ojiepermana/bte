#include "Transport.h"
#include <arm_acle.h>
#include <curl/curl.h>
#include <errno.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

// Apple Silicon is little endian. Read unaligned words without aliasing.
uint32_t gcs_crc32c(uint32_t previous, const void *bytes, size_t length) {
    uint32_t crc = ~previous;
    const uint8_t *p = bytes;
    while (length >= 8) {
        uint64_t word;
        memcpy(&word, p, 8);
        crc = __crc32cd(crc, word);
        length -= 8;
        p += 8;
    }
    while (length--) crc = __crc32cb(crc, *p++);
    return ~crc;
}

struct sink {
    int fd;
    size_t left;
    char *headers;
    size_t space;
};

static size_t receive(char *data, size_t size, size_t count, void *context) {
    struct sink *sink = context;
    size_t bytes = size * count;
    if (bytes > sink->left) return 0;
    sink->left -= bytes;
    for (size_t offset = 0; offset < bytes;) {
        ssize_t n = write(sink->fd, data + offset, bytes - offset);
        if (n < 0 && errno == EINTR) continue;
        if (n <= 0) return 0;
        offset += n;
    }
    return bytes;
}

static size_t header(char *data, size_t size, size_t count, void *context) {
    struct sink *sink = context;
    size_t bytes = size * count;
    if (bytes >= sink->space || memchr(data, 0, bytes)) return 0;
    memcpy(sink->headers, data, bytes);
    sink->headers += bytes;
    sink->space -= bytes;
    *sink->headers = 0;
    return bytes;
}

// One fresh system connection. No shared cache, redirects, proxy or retries.
long gcs_request(const char *url, const char *method, const char *headers,
                 const void *body, size_t length, int fd, size_t limit,
                 char *response, size_t capacity) {
    struct sink sink = {fd, limit, response, capacity};
    long status = 0;
    CURL *curl = curl_easy_init();
    struct curl_slist *fields = NULL;
    char *lines = strdup(headers), *cursor = lines;
    if (!curl || !lines) goto done;
    while (cursor) {
        char *line = strsep(&cursor, "\n");
        struct curl_slist *next = curl_slist_append(fields, line);
        if (!next) goto done;
        fields = next;
    }
#define SET(option, value) if (curl_easy_setopt(curl, CURLOPT_##option, value)) goto done
    SET(URL, url);
    SET(PATH_AS_IS, 1L);
    SET(PROXY, "");
    SET(HTTP_VERSION, (long)CURL_HTTP_VERSION_1_1);
    SET(HTTPHEADER, fields);
    SET(CONNECTTIMEOUT, 10L);
    SET(TIMEOUT, 600L);
    SET(NOSIGNAL, 1L);
    SET(WRITEFUNCTION, receive);
    SET(WRITEDATA, &sink);
    SET(HEADERFUNCTION, header);
    SET(HEADERDATA, &sink);
    if (strcmp(method, "GET")) {
        SET(POSTFIELDS, body ? body : "");
        SET(POSTFIELDSIZE_LARGE, (curl_off_t)length);
    }
    SET(CUSTOMREQUEST, method);
    if (curl_easy_perform(curl) == CURLE_OK)
        curl_easy_getinfo(curl, CURLINFO_RESPONSE_CODE, &status);
done:
    curl_easy_cleanup(curl);
    curl_slist_free_all(fields);
    free(lines);
    return status;
}
