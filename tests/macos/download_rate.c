#include "../../apps/bdsm/rate.h"
#include <assert.h>

int main(void) {
    DownloadRate r = { .limit = 2 };
    measure_rate(&r, 1999, 1999);
    assert(r.sample == 0 && r.limit == 2);
    measure_rate(&r, 2000, 2000);
    measure_rate(&r, 4000, 4080);
    assert(r.limit == 2 && r.baseline == 1040);
    measure_rate(&r, 6000, 6264);
    assert(r.limit == 3 && r.trial);
    measure_rate(&r, 8000, 8448);
    assert(r.limit == 2 && !r.trial);
    for (int i = 0; i < 10; i++)
        measure_rate(&r, r.sample + 2000, r.measured + 4 * r.baseline);
    assert(r.limit == 8);
}
