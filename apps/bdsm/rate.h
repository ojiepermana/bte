#ifndef BDSM_RATE_H
#define BDSM_RATE_H
#include "worker.h"

typedef struct {
    Number limit, sample, baseline, measured;
    bool trial;
} DownloadRate;

static void measure_rate(DownloadRate *r, Number time, Number bytes) {
    Number elapsed = time - r->sample;
    if (elapsed < 2000) return;
    Number rate = (bytes - r->measured) * 1000 / elapsed;
    if (r->trial && rate <= r->baseline) {
        r->limit--;
        r->trial = false;
    } else {
        r->trial = r->limit < 8 && r->baseline > 0 && rate * 100 >= r->baseline * 105;
        if (r->trial) r->limit++;
    }
    r->baseline = rate;
    r->measured = bytes;
    r->sample = time;
}
#endif
