// In-process AX driver for disposable BDSM windows. No system-wide input.
#import <AppKit/AppKit.h>
#include <dlfcn.h>

static NSArray<NSString *> *steps;
static NSUInteger indexOfStep;
static int retries;

static void collect(id node, NSMutableDictionary *buttons, NSMutableArray *lines) {
    NSString *role = [node accessibilityRole];
    if ([role isEqual:NSAccessibilityButtonRole]) {
        NSString *title = [node accessibilityTitle];
        if (!title.length || buttons[title]) exit(20);
        buttons[title] = node;
    } else if ([role isEqual:NSAccessibilityStaticTextRole]) {
        NSString *text = [node accessibilityValue];
        if (text.length) [lines addObject:text];
    }
    for (id child in [node accessibilityChildren]) collect(child, buttons, lines);
}

static void advance(void) {
    // The alert driver owns modal buttons. Resume the window script after it closes.
    if (NSApp.modalWindow) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 150 * NSEC_PER_MSEC),
                       dispatch_get_main_queue(), ^{ advance(); });
        return;
    }
    NSMutableDictionary *buttons = [NSMutableDictionary new];
    NSMutableArray *lines = [NSMutableArray new];
    NSView *view = nil;
    for (NSWindow *window in NSApp.windows) {
        if (window.visible) {
            view = window.contentView;
            collect(view, buttons, lines);
        }
    }
    NSString *action = steps[indexOfStep];
    NSString *text = [lines componentsJoinedByString:@" | "];
    BOOL ready = [action hasPrefix:@"?"] ? [text containsString:[action substringFromIndex:1]]
                                         : buttons[action] != nil;
    if (ready) {
        printf("AX %s | %s\n", action.UTF8String, text.UTF8String);
        fflush(stdout);
        if (getenv("BDSM_AX_CAPTURE") && view) {
            // The Metal surface is not included by cacheDisplayInRect.
            CGImageRef (*capture)(CGRect, CGWindowListOption, CGWindowID, CGWindowImageOption) =
                dlsym(RTLD_DEFAULT, "CGWindowListCreateImage");
            if (!capture) exit(23);
            CGImageRef image = capture(CGRectNull, kCGWindowListOptionIncludingWindow,
                                       view.window.windowNumber, kCGWindowImageBoundsIgnoreFraming);
            if (!image) exit(24);
            NSBitmapImageRep *rep = [[NSBitmapImageRep alloc] initWithCGImage:image];
            CGImageRelease(image);
            NSString *file = [NSString stringWithFormat:@"worker-%d-%lu.png", getpid(), indexOfStep];
            [[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}]
                writeToFile:file atomically:YES];
        }
        retries = 0;
        indexOfStep++;
        if (buttons[action] && ![buttons[action] accessibilityPerformPress]) exit(21);
        if (indexOfStep == steps.count) return;
    } else if (++retries > 100) {
        NSLog(@"Missing %@ in %@, %@", action, text, buttons.allKeys);
        exit(22);
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 150 * NSEC_PER_MSEC),
                   dispatch_get_main_queue(), ^{ advance(); });
}

__attribute__((constructor)) static void start(void) {
    unsetenv("DYLD_INSERT_LIBRARIES");
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 500 * NSEC_PER_MSEC),
                   dispatch_get_main_queue(), ^{
        steps = [NSProcessInfo.processInfo.environment[@"BDSM_AX"] componentsSeparatedByString:@"\n"];
        if (steps.count) advance();
    });
}
