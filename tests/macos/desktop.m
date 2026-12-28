// Loaded only by desktop.py in disposable local builds. No global input events.
#import <AppKit/AppKit.h>

static NSMutableDictionary<NSString *, id> *buttons;
static NSMutableArray *rows;
static NSString *summary;
static NSRect summaryFrame;
static NSWindow *window;
static int step;

static void require(BOOL ok, NSString *why) {
    if (!ok) {
        fprintf(stderr, "step %d: %s\n", step, why.UTF8String);
        exit(1);
    }
}

static void visit(id node) {
    NSString *role = [node accessibilityRole];
    if ([role isEqual:NSAccessibilityButtonRole]) {
        NSString *name = [node accessibilityTitle];
        require(name.length && !buttons[name], @"Missing or duplicate action");
        buttons[name] = node;
    } else if ([role isEqual:NSAccessibilityRowRole]) {
        [rows addObject:node];
    } else if ([role isEqual:NSAccessibilityStaticTextRole]) {
        NSString *value = [node accessibilityValue];
        if ([value containsString:@"KiB/dtk"]) {
            summary = value;
            summaryFrame = [node accessibilityFrame];
        }
    }
    for (id child in [node accessibilityChildren]) visit(child);
}

static void press(NSString *name) {
    require([buttons[name] accessibilityPerformPress], name);
}

static void key(unsigned short code, NSString *text) {
    for (int up = 0; up < 2; ++up) {
        NSEvent *event = [NSEvent keyEventWithType:up ? NSEventTypeKeyUp : NSEventTypeKeyDown
            location:NSZeroPoint modifierFlags:0 timestamp:NSProcessInfo.processInfo.systemUptime
            windowNumber:window.windowNumber context:nil characters:text
            charactersIgnoringModifiers:text isARepeat:NO keyCode:code];
        [NSApp postEvent:event atStart:NO];
    }
}

static void fits(NSString *value, NSRect frame, CGFloat padding) {
    NSSize size = [value sizeWithAttributes:@{NSFontAttributeName: [NSFont systemFontOfSize:20]}];
    require(size.width + padding <= NSWidth(frame) && size.height <= NSHeight(frame), value);
}

static void check(void) {
    if (!window) {
        for (NSWindow *candidate in NSApp.windows) {
            if (candidate.visible) window = candidate;
        }
    }
    buttons = [NSMutableDictionary new];
    rows = [NSMutableArray new];
    summary = nil;
    visit(window.contentView);
    require(buttons.count == 10 && summary.length, @"Incomplete accessibility tree");
    NSString *first = [rows.firstObject accessibilityLabel];
    NSString *last = [rows.lastObject accessibilityLabel];
    NSString *focus = @"";
    for (NSString *name in buttons) {
        if ([buttons[name] isAccessibilityFocused]) focus = name;
    }
    BOOL active = step >= 2 && step <= 15;
    BOOL dark = step >= 3 && step <= 16;
    BOOL large = step >= 4;
    require(buttons[dark ? @"Tema terang" : @"Tema gelap"] != nil, @"Theme");
    require(buttons[large ? @"Teks biasa" : @"Perbesar teks"] != nil, @"Text size");
    require(buttons[step >= 5 ? @"Gerak biasa" : @"Minim gerak"] != nil, @"Motion");
    require([summary containsString:active ? @"Berjalan" : @"Dijeda"], @"Live status");
    if (step >= 5) require(![summary containsString:@"•"], @"Motion still active");
    if (step >= 1 && step <= 16) require([focus isEqual:active ? @"Jeda" : @"Mulai"], @"Focus");
    if (large) {
        for (NSString *name in buttons) fits(name, [buttons[name] accessibilityFrame], 16);
        fits(summary, summaryFrame, 0);
    }
    BOOL small = step >= 11;
    require(rows.count == (small ? 4 : large ? 9 : 12), @"Visible row count");
    NSInteger start = 1;
    if (step == 6 || step == 8) start = 50001;
    if (step == 7) start = 50010;
    if (step == 12) start = 5;
    if (step == 14) start = 99997;
    if (step == 9) start = 99992;
    for (id row in rows) {
        NSString *prefix = [NSString stringWithFormat:@"Pekerjaan %ld ", (long)start++];
        require([[row accessibilityLabel] hasPrefix:prefix], @"Wrong visible row");
        require(NSHeight([row accessibilityFrame]) == (large ? 48 : 36), @"Row height");
    }
    if (step == 10) {
        require(![summary containsString:@"   0%"] && ![summary containsString:@"   0 KiB"]
                && ![summary containsString:@"Sisa 0"], @"Counters did not advance");
    }
    if (step == 2 || step == 9 || step == 16) {
        printf("%s ... %s | %s\n", first.UTF8String, last.UTF8String, summary.UTF8String);
    }
    switch (step) {
        case 0: key(48, @"\t"); break;
        case 1: key(49, @" "); break;
        case 2: press(@"Tema gelap"); break;
        case 3: press(@"Perbesar teks"); break;
        case 4: press(@"Minim gerak"); break;
        case 5: press(@"Tengah"); break;
        case 6: press(@"Berikutnya"); break;
        case 7: press(@"Sebelumnya"); break;
        case 8: press(@"Akhir"); break;
        case 9: press(@"Awal"); break;
        case 10:
            require(window.contentMinSize.width >= 800 && window.contentMinSize.height >= 400,
                    @"Window permits clipped controls");
            [window setContentSize:window.contentMinSize];
            break;
        case 11: key(121, @"\uF72D"); break;
        case 12: key(116, @"\uF72C"); break;
        case 13: key(119, @"\uF72B"); break;
        case 14: key(115, @"\uF729"); break;
        case 15: key(49, @" "); break;
        case 16: press(@"Tema terang"); break;
        case 17:
            press(@"Tutup");
            puts("AX complete");
            fflush(stdout);
            return;
    }
    step++;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 220 * NSEC_PER_MSEC),
                   dispatch_get_main_queue(), ^{ check(); });
}

__attribute__((constructor)) static void start(void) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC),
                   dispatch_get_main_queue(), ^{ check(); });
}
