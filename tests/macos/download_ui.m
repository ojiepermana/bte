// Exercise the real alerts in a disposable process, without sending system input.
#import <AppKit/AppKit.h>
#import <objc/runtime.h>

@interface NSAlert (DownloadProbe)
@end
@implementation NSAlert (DownloadProbe)
- (NSModalResponse)probeModal {
    static int row;
    NSString *title = self.messageText;
    NSUInteger button = 0;
    if ([title isEqual:@"Unduhan baru"]) {
        NSScrollView *view = (NSScrollView *)self.accessoryView;
        NSString *base = NSProcessInfo.processInfo.environment[@"TEST_HTTP"];
        [(NSTextView *)view.documentView setString:[NSString stringWithFormat:@"%@/first\nbad\n%@/second", base, base]];
    } else if ([title isEqual:@"Tinjau unduhan"]) {
        row++;
        if (row == 2) {
            if (![self.informativeText containsString:@"URL tidak sah"]) exit(42);
            button = 1;
        } else if (row > 3) exit(43);
        for (NSView *view in self.accessoryView.subviews) {
            if ([view.accessibilityLabel isEqual:@"Folder"])
                [(NSTextField *)view setStringValue:NSProcessInfo.processInfo.environment[@"TEST_FOLDER"]];
        }
    } else if ([title isEqual:@"Kelola unduhan"]) {
        for (NSView *view in self.accessoryView.subviews) {
            if (![view isKindOfClass:NSScrollView.class]) continue;
            NSView *rows = [(NSScrollView *)view documentView];
            for (NSView *row in rows.subviews)
                if ([row isKindOfClass:NSButton.class]) [(NSButton *)row setState:NSControlStateValueOn];
        }
    } else if ([title isEqual:@"1 diterapkan, 1 dilewati"]) {
        if (![self.informativeText containsString:@"2 · Tindakan tidak sesuai status"]) exit(45);
    } else if ([title hasPrefix:@"HTTP tidak"]) button = 1;
    else exit(44);
    printf("Panel %s %lu\n", title.UTF8String, button);
    fflush(stdout);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 150 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
        [self.buttons[button] performClick:nil];
    });
    return [self probeModal];
}
+ (void)load {
    method_exchangeImplementations(class_getInstanceMethod(self, @selector(runModal)),
                                   class_getInstanceMethod(self, @selector(probeModal)));
}
@end
