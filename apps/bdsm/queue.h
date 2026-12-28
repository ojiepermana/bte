#import <Foundation/Foundation.h>
#include "worker.h"

typedef struct {
    Number downloads, sends, target, incoming, outgoing, fileIn, fileOut;
    Number opens, closes, unmetered, prefer, served;
} QueuePolicy;

typedef struct {
    bool online, metered, powered, approved;
} Conditions;

typedef enum { Download, Upload, ReadBack } Direction;
typedef struct { Number second, incoming, outgoing; } Usage;

extern QueuePolicy policy;
bool load_policy(void);
const char *configure_queue(NSDictionary *options);
// 026 supplies approved jobs and current conditions on the worker loop.
// Check again at each part boundary. The caller owns the job version.
bool claim_send(Number job, Number version, Number utc, Conditions env);
bool send_allowed(Number job, Number version, Number utc, Conditions env);
Number charge(Usage *file, Direction direction, Number wanted, Number second);
