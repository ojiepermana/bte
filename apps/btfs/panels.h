#import <Foundation/Foundation.h>
#include "worker.h"

NSDictionary *copy_claims(NSString *source, struct stat *input, NSString *part,
                          struct stat *output, NSString *target);
sqlite3 *copy_registry(bool provision);
NSDictionary *current_tab(NSDictionary *layout, NSInteger side);
