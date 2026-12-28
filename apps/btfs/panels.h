#import <Foundation/Foundation.h>
#include "worker.h"

NSDictionary *copy_claims(NSString *source, struct stat *input, NSString *part,
                          struct stat *output, NSString *target);
sqlite3 *copy_registry(bool provision);
NSDictionary *current_tab(NSDictionary *layout, NSInteger side);
NSString *fold_name(NSString *name);
bool claims_available(NSDictionary *required, sqlite3 *db, NSString *owner);
int directory_fd(NSString *path);
BOOL sql(sqlite3 *db, const char *format, ...);
NSDictionary *entries(int fd);
NSDictionary *connection_request(NSDictionary *request);
NSDictionary *policy(int fd);
BOOL consent(NSDictionary *profile, NSDictionary *request);
NSDictionary *inventory_request(NSDictionary *request);
NSDictionary *mutation_claims(NSString *parent, NSString *old, struct stat *file, NSString *name);
