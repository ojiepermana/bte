#include <unistd.h>
// Operate native controls in the disposable BTFS process, with a local drag
// fixture. No global event injection or access to another application's UI.
#import <AppKit/AppKit.h>

@interface Drop : NSObject
@property id draggingSource;
@property NSPasteboard *draggingPasteboard;
@end
@implementation Drop
@end

static id findButton(id node, NSString *title) {
    if (![node respondsToSelector:@selector(accessibilityRole)]) return nil;
    if ([[node accessibilityRole] isEqual:NSAccessibilityButtonRole] &&
        [[node accessibilityTitle] isEqual:title]) return node;
    for (id child in [node accessibilityChildren]) {
        id hit = findButton(child, title);
        if (hit) return hit;
    }
    return nil;
}

static void check(BOOL ok, const char *step) {
    if (!ok) { fprintf(stderr, "failed %s\n", step); exit(42); }
}

static void advance(void) {
    static int phase, turns;
    if (++turns > 150) { fprintf(stderr, "timeout %d\n", phase); exit(41); }
    NSWindow *window = NSApp.modalWindow;
    if (phase == 0) {
        for (NSWindow *main in NSApp.windows) {
            id button = findButton(main.contentView, @"Dua panel");
            if (!button) continue;
            phase++;
            [button accessibilityPerformPress];
            return;
        }
        return;
    }
    if (phase == 9 && !window) {
        if (getenv("PANEL_REPLACED")) { puts("detached"); exit(0); }
        return;
    }
    if (!window) return;
    if (getenv("PANEL_INVENTORY")) {
        if (phase == 1 && [window.title isEqual:@"BTFS · Salin lokal"]) {
            phase++;
            [findButton(window.contentView, @"Inventaris…") performClick:nil];
        } else if (phase == 2 && [window.title isEqual:@"Inventaris lokal"]) {
            id panel = window.delegate;
            NSTableView *table = [panel valueForKey:@"table"];
            check((getenv("PANEL_PARTIAL") ? table.numberOfRows > 0 : table.numberOfRows == 3) && table.visibleRect.size.height > 40, "inventory rows");
            if (getenv("PANEL_PARTIAL")) {
                check(![[panel valueForKey:@"all"] isEnabled], "all before completion");
                [findButton(window.contentView, @"Pilih terlihat") performClick:nil];
                NSInteger selected = table.numberOfSelectedRows;
                [findButton(window.contentView, @"Batal pencarian") performClick:nil];
                check(selected > 0 && selected == table.numberOfSelectedRows &&
                    ![[panel valueForKey:@"make"] isEnabled] &&
                    [[[panel valueForKey:@"status"] stringValue] containsString:@"Dibatalkan"], "cancel selections");
                NSArray *visible = [panel valueForKey:@"visible"];
                NSUInteger i = 0;
                while (i < visible.count && ![visible[i][@"kind"] isEqual:@"File"]) i++;
                check(i < visible.count, "partial file");
                [table selectRowIndexes:[NSIndexSet indexSetWithIndex:i] byExtendingSelection:NO];
                phase = 5;
                [findButton(window.contentView, @"Tinjau Salin") performClick:nil];
                return;
            }
            [findButton(window.contentView, @"Pilih semua hasil") performClick:nil];
            check([[[panel valueForKey:@"total"] stringValue] containsString:@"2 file diketahui · 7 byte"], "unique totals");
            [[panel valueForKey:@"pattern"] setStringValue:@"*.txt"];
            [[panel valueForKey:@"name"] setStringValue:@"anak"];
            [[panel valueForKey:@"minimum"] setStringValue:@"3"];
            [[panel valueForKey:@"since"] setStringValue:@"1"];
            [[panel valueForKey:@"kind"] selectItemWithTitle:@"File"];
            [findButton(window.contentView, @"Filter") performClick:nil];
            check(table.numberOfRows == 1, "filters");
            [[panel valueForKey:@"target"] setStringValue:@"baru"];
            phase++;
            [findButton(window.contentView, @"Buat folder") performClick:nil];
        } else if (phase == 5 && findButton(window.contentView, @"Setujui salinan")) {
            puts("partial cancellation retains selection and opens subset review");
            exit(0);
        } else if (phase == 3 && findButton(window.contentView, @"Setujui")) {
            phase++;
            [findButton(window.contentView, @"Setujui") performClick:nil];
        } else if (phase == 4 && [window.title isEqual:@"Inventaris lokal"]) {
            puts("native filters, unique selection, create");
            exit(0);
        }
        return;
    }
    if (getenv("PANEL_CONNECTION") && phase >= 10) {
        if (phase == 11) {
            if (!findButton(window.contentView, @"OK")) return;
            puts("production badge and connection dialog");
            exit(0);
        }
        id probe = findButton(window.contentView, @"Uji koneksi");
        if (!probe) return;
        phase++;
        [probe performClick:nil];
        return;
    }
    if (phase == 2 || phase == 4 || phase == 6) {
        id button = findButton(window.contentView, phase == 2 ? @"Batal" : @"Setujui salinan");
        if (!button) return;
        phase++;
        [button performClick:nil];
        return;
    }
    if (![window.title isEqual:@"BTFS · Salin lokal"]) return;
    id workspace = window.delegate;
    NSArray *panes = [workspace valueForKey:@"sides"];
    NSTableView *left = [panes[0] valueForKey:@"table"], *right = [panes[1] valueForKey:@"table"];
    if (phase == 1) {
        check(left.visibleRect.size.width > 200 && right.visibleRect.size.height > 40, "visible panels");
        if (getenv("PANEL_CONNECTION")) {
            check([[[panes[0] valueForKey:@"location"] stringValue] containsString:@"⚠ Produksi"], "badge");
            phase = 10;
            [findButton([panes[0] valueForKey:@"view"], @"Koneksi…") performClick:nil];
            return;
        }
        if (getenv("PANEL_PRODUCTION")) {
            check([[[panes[1] valueForKey:@"location"] stringValue] containsString:@"⚠ Produksi"], "badge");
            [findButton(window.contentView, @"Tukar panel") performClick:nil];
            phase = 3;
            return;
        }
        if (getenv("PANEL_SESSION")) {
            phase = 9;
            raise(SIGSTOP);
            [findButton(window.contentView, @"Tukar panel") performClick:nil];
            return;
        }
        if (getenv("PANEL_REOPEN")) {
            check(right.visibleRect.origin.y == 255 && right.selectedRow >= 0 && [[[workspace valueForKey:@"drawer"] string] containsString:@"Terverifikasi"], "restore");
            puts("restored");
            exit(0);
        }
        if (getenv("PANEL_LIMIT")) {
            NSSearchField *filter = [panes[0] valueForKey:@"filter"];
            NSButton *transfer = [workspace valueForKey:@"transferButton"];
            filter.stringValue = [@"x" stringByPaddingToLength:60000 withString:@"x" startingAtIndex:0];
            [filter.delegate controlTextDidChange:[NSNotification notificationWithName:NSControlTextDidChangeNotification object:filter]];
            check(!transfer.enabled, "frame limit");
            [findButton([panes[0] valueForKey:@"view"], @"Tutup tab") performClick:nil];
            check(transfer.enabled, "restored action");
            puts("limit recovered");
            exit(0);
        }
        if (getenv("PANEL_CLOSE")) {
            phase = 6;
            [[workspace valueForKey:@"transferButton"] performClick:nil];
            return;
        }
        [findButton(window.contentView, @"Tandai") performClick:nil];
        [findButton(window.contentView, @"Simpan pasangan") performClick:nil];
        [left.enclosingScrollView.contentView scrollToPoint:NSMakePoint(0, 230)];
        check(left.visibleRect.origin.y == 230, "scroll");
        NSPopUpButton *tabs = [panes[0] valueForKey:@"tabs"];
        for (int i = 1; i >= 0; --i) {
            [tabs selectItemAtIndex:i];
            [tabs sendAction:tabs.action to:tabs.target];
        }
        check(left.visibleRect.origin.y == 230, "tab switch");
        [left.enclosingScrollView.contentView scrollToPoint:NSMakePoint(0, 255)];
        [findButton(window.contentView, @"Tukar panel") performClick:nil];
        check(right.selectedRow >= 0 && right.visibleRect.origin.y == 255, "swap");
        phase++;
        NSEvent *event = [NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint
            modifierFlags:NSEventModifierFlagCommand timestamp:0 windowNumber:window.windowNumber
            context:nil characters:@"k" charactersIgnoringModifiers:@"k" isARepeat:NO keyCode:40];
        [window.contentView performKeyEquivalent:event];
    } else if (phase == 3) {
        Drop *drop = [Drop new];
        drop.draggingSource = right;
        drop.draggingPasteboard = [NSPasteboard pasteboardWithUniqueName];
        [drop.draggingPasteboard writeObjects:@[[right.dataSource tableView:right pasteboardWriterForRow:right.selectedRow]]];
        check([right.dataSource tableView:right validateDrop:(id)drop proposedRow:0 proposedDropOperation:0] == NSDragOperationNone, "same panel");
        check([left.dataSource tableView:left validateDrop:(id)drop proposedRow:0 proposedDropOperation:0] == NSDragOperationCopy, "direction");
        phase++;
        check([left.dataSource tableView:left acceptDrop:(id)drop row:0 dropOperation:0], "drop");
        [drop.draggingPasteboard releaseGlobally];
    } else if (phase == 7) {
        if (![[[workspace valueForKey:@"drawer"] string] containsString:@"Menyalin"]) return;
        check([left selectedRow] >= 0, "active source");
        NSButton *close = findButton([panes[0] valueForKey:@"view"], @"Tutup tab");
        check(close != nil, "close button");
        [close performClick:nil];
        check(left.selectedRow == -1 && !unlink("hold-copy"), "closed while active");
        phase++;
    } else if (phase == 8) {
        if (![[[workspace valueForKey:@"drawer"] string] containsString:@"Terverifikasi"]) return;
        puts("source tab closed while copying, result verified");
        exit(0);
    } else if (phase == 5) {
        if (getenv("PANEL_PRODUCTION")) {
            if (![[[workspace valueForKey:@"notice"] stringValue] containsString:@"Tinjau ulang"]) return;
            puts("drag into production held without typed consent");
            exit(0);
        }
        if (![[[workspace valueForKey:@"drawer"] string] containsString:@"Terverifikasi"]) return;
        puts("keyboard cancel, drag confirm, drawer verified");
        exit(0);
    }
}

__attribute__((constructor)) static void start(void) {
    unsetenv("DYLD_INSERT_LIBRARIES");
    dispatch_async(dispatch_get_main_queue(), ^{
        NSTimer *timer = [NSTimer timerWithTimeInterval:0.12 repeats:YES block:^(NSTimer *tick) {
            // Each step may enter a nested modal run loop.
            [NSRunLoop.currentRunLoop performInModes:@[NSDefaultRunLoopMode, NSModalPanelRunLoopMode] block:^{ advance(); }];
        }];
        [NSRunLoop.currentRunLoop addTimer:timer forMode:NSRunLoopCommonModes];
        [NSRunLoop.currentRunLoop addTimer:timer forMode:NSModalPanelRunLoopMode];
    });
}
