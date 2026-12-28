#import <Foundation/Foundation.h>
#include "worker.h"
#include <sys/stat.h>
NSString *opaque(NSString *value);
NSDictionary *public_rights(NSString *work, NSString *final, struct stat *file);
sqlite3 *lock_registry(bool provision);
bool apply_rights(sqlite3 *registry, Number download, NSString *owner, NSDictionary *rights);
bool release_rights(Number download, NSString *owner);
NSURL *public_url(NSString *input);
