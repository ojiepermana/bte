// Loaded only by desktop.py in disposable local builds. No global input events.
#import <AppKit/AppKit.h>

static NSMutableDictionary<NSString *, id> *buttons;
static NSMutableArray *rows;
static NSString *summary;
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
        if ([value containsString:@"KiB/dtk"]) summary = value;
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
    BOOL active = step >= 2 && step <= 10;
    BOOL dark = step >= 3 && step <= 11;
    BOOL large = step >= 4;
    require(buttons[dark ? @"Tema terang" : @"Tema gelap"] != nil, @"Theme");
    require(buttons[large ? @"Teks biasa" : @"Perbesar teks"] != nil, @"Text size");
    require(buttons[step >= 5 ? @"Gerak biasa" : @"Minim gerak"] != nil, @"Motion");
    require([summary containsString:active ? @"Berjalan" : @"Dijeda"], @"Live status");
    if (step >= 5) require(![summary containsString:@"•"], @"Motion still active");
    if (step >= 1 && step <= 11) require([focus isEqual:active ? @"Jeda" : @"Mulai"], @"Focus");
    require(rows.count == (large ? 9 : 12), @"Visible row count");
    NSInteger start = 1;
    if (step == 6 || step == 8) start = 50001;
    if (step == 7) start = 50010;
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
    if (step == 2 || step == 9 || step == 11) {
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
        case 10: key(49, @" "); break;
        case 11: press(@"Tema terang"); break;
        case 12:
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
