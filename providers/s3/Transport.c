#include "Transport.h"
#include <curl/curl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

struct sink {
    int fd;
    size_t left;
    char *headers;
    size_t space;
};

static size_t receive(char *data, size_t size, size_t count, void *opaque) {
    struct sink *sink = opaque;
    size_t bytes = size * count;
    if (bytes > sink->left) return 0;
    sink->left -= bytes;
    for (size_t offset = 0; offset < bytes;) {
        ssize_t n = write(sink->fd, data + offset, bytes - offset);
        if (n <= 0) return 0;
        offset += n;
    }
    return bytes;
}

static size_t header(char *data, size_t size, size_t count, void *opaque) {
    struct sink *sink = opaque;
    size_t bytes = size * count;
    if (bytes >= sink->space) return 0;
    memcpy(sink->headers, data, bytes);
    sink->headers += bytes;
    sink->space -= bytes;
    *sink->headers = 0;
    return bytes;
}

// One transfer, no redirect, proxy, shared connection or application retry.
long s3_request(const char *url, const char *region, const char *user,
                const char *secret, const char *method, const char *headers,
                const void *body, size_t length, int output, size_t limit,
                char *response, size_t capacity) {
    struct sink sink = {output, limit, response, capacity};
    long status = 0;
    char signing[128];
    CURL *curl = curl_easy_init();
    struct curl_slist *fields = NULL;
    char *lines = strdup(headers), *cursor = lines;
    if (!curl || !lines || snprintf(signing, sizeof signing, "aws:amz:%s:s3", region)
        >= (int)sizeof signing) goto done;
    while (cursor) {
        char *line = strsep(&cursor, "\n");
        if (!*line) continue;
        struct curl_slist *next = curl_slist_append(fields, line);
        if (!next) goto done;
        fields = next;
    }
#define SET(option, value) if (curl_easy_setopt(curl, CURLOPT_##option, value)) goto done
    SET(URL, url);
    SET(PROXY, "");
    SET(USERNAME, user);
    SET(PASSWORD, secret);
    SET(AWS_SIGV4, signing);
    SET(HTTPHEADER, fields);
    SET(CONNECTTIMEOUT, 10L);
    SET(TIMEOUT, 600L);
    SET(NOSIGNAL, 1L);
    SET(WRITEFUNCTION, receive);
    SET(WRITEDATA, &sink);
    SET(HEADERFUNCTION, header);
    SET(HEADERDATA, &sink);
    if (!strcmp(method, "HEAD")) {
        SET(NOBODY, 1L);
    } else if (!strcmp(method, "PUT") || !strcmp(method, "POST")) {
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
