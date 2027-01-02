// Exercise the real manager and picker in the isolated process only.
#import <AppKit/AppKit.h>
#import <objc/runtime.h>

@interface NSAlert (SiteProbe)
@end
@implementation NSAlert (SiteProbe)
- (NSModalResponse)siteProbe {
    NSUInteger index = 0;
    if ([self.messageText isEqual:@"Site Manager"]) {
        if (![self.informativeText containsString:@"dropbox.com"]) exit(40);
        NSPopUpButton *accounts = (NSPopUpButton *)self.accessoryView.subviews.firstObject;
        if (accounts.numberOfItems != 2 || ![accounts.title containsString:@"Work"]) exit(41);
    } else if ([self.messageText isEqual:@"Memeriksa Dropbox"]) {
        return [self siteProbe];
    } else if ([self.messageText isEqual:@"Berkas Dropbox"]) {
        NSScrollView *scroll = (NSScrollView *)self.accessoryView;
        if ([[scroll.documentView subviews] count] != 12) exit(42);
        index = 1;
    } else exit(43);
    printf("Panel %s\n", self.messageText.UTF8String);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 150 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
        [self.buttons[index] performClick:nil];
    });
    return [self siteProbe];
}
+ (void)load {
    method_exchangeImplementations(class_getInstanceMethod(self, @selector(runModal)),
                                   class_getInstanceMethod(self, @selector(siteProbe)));
}
@end
