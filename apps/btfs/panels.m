#import <AppKit/AppKit.h>
#import "panels.h"

static NSDictionary *call(NSDictionary *request) {
    NSData *json = [NSJSONSerialization dataWithJSONObject:request options:0 error:nil];
    char reply[65536];
    int n = panel_exchange(json.bytes, json.length, reply);
    if (n == -12 || n == -2) return @{@"session":@(n == -12 ? 12 : 1), @"error":@"Sesi berakhir."};
    if (n > 0) {
        NSData *data = [NSData dataWithBytes:reply length:n];
        id result = [NSJSONSerialization JSONObjectWithData:data options:NSJSONReadingMutableContainers error:nil];
        if ([result isKindOfClass:NSDictionary.class] && [result count]) return result;
    }
    return @{@"error":@"Worker tidak tersedia. Buka ulang dan periksa laci."};
}

static NSMutableDictionary *tabAt(NSString *dir) {
    return [@{@"dir":dir, @"choice":@"", @"filter":@"", @"scroll":@0, @"reverse":@NO,
              @"history":[@[dir] mutableCopy], @"at":@0} mutableCopy];
}

static NSStackView *stack(NSArray *views, BOOL vertical) {
    NSStackView *row = [NSStackView stackViewWithViews:views];
    row.orientation = vertical ? NSUserInterfaceLayoutOrientationVertical : NSUserInterfaceLayoutOrientationHorizontal;
    row.alignment = vertical ? NSLayoutAttributeLeading : NSLayoutAttributeCenterY;
    row.spacing = 8;
    if (vertical) for (NSView *view in views) [view.widthAnchor constraintEqualToAnchor:row.widthAnchor].active = YES;
    return row;
}

static NSButton *button(NSString *title, id owner, SEL action) {
    return [NSButton buttonWithTitle:title target:owner action:action];
}

static NSString *badge(NSDictionary *p) {
    if (p[@"error"]) return @"Tidak tersedia";
    if (!p[@"root"]) return @"Manual tanpa profil";
    return [NSString stringWithFormat:@"%@%@ · %@ · v%@%@",
        [p[@"production"] boolValue] ? @"⚠ Produksi · " : @"", p[@"alias"],
        [p[@"writable"] boolValue] ? @"Baca dan tulis" : @"Baca saja", p[@"version"],
        [p[@"online"] boolValue] ? @"" : @" · Offline"];
}

static NSTextField *field(NSString *label) {
    NSTextField *text = [NSTextField textFieldWithString:@""];
    text.placeholderString = label;
    text.accessibilityLabel = label;
    return text;
}

static BOOL approve(NSAlert *alert, NSDictionary *profile, NSMutableDictionary *request) {
    NSTextField *alias = field(@"Ketik alias"), *count = field(@"Ketik jumlah item");
    if ([profile[@"production"] boolValue]) {
        NSStackView *form = stack(@[alias,count],YES);
        form.frame = NSMakeRect(0,0,300,56);
        alert.accessoryView = form;
    }
    if ([alert runModal] != NSAlertSecondButtonReturn) return NO;
    request[@"alias"] = alias.stringValue;
    request[@"count"] = count.stringValue;
    return YES;
}

static NSString *report(NSDictionary *p) {
    NSString *time = p[@"time"] ? [NSDateFormatter localizedStringFromDate:
        [NSDate dateWithTimeIntervalSince1970:[p[@"time"] doubleValue]]
        dateStyle:NSDateFormatterMediumStyle timeStyle:NSDateFormatterMediumStyle] : @"Belum diuji";
    return [NSString stringWithFormat:@"%@ · UID %@\n%@\n%@\n%@%@",
        badge(p),p[@"uid"],p[@"root"] ?: @"Lokasi lokal",time,p[@"report"] ?: @"",
        p[@"residue"] ? [NSString stringWithFormat:@"\nPeriksa sisa %@ di akar sebelum membersihkan secara manual.",p[@"residue"]] : @""];
}

@class Pane;
@interface Workspace : NSObject <NSWindowDelegate>
@property NSMutableDictionary *state;
@property NSNumber *version;
@property NSArray<Pane *> *sides;
@property NSPanel *window;
@property NSTextField *notice;
@property NSTextView *drawer;
@property NSButton *transferButton;
@property NSPopUpButton *favorites;
@property NSTimer *timer;
@property int sessionEnd;
- (void)refresh;
- (void)persist;
- (void)direction;
- (void)review;
- (void)reviewSelection:(NSDictionary *)row;
@end

@interface Pane : NSObject <NSTableViewDataSource, NSTableViewDelegate, NSSearchFieldDelegate>
@property (weak) Workspace *owner;
@property NSInteger side;
@property NSStackView *view;
@property NSTableView *table;
@property NSScrollView *scroll;
@property NSPopUpButton *tabs, *marks;
@property NSSearchField *filter;
@property NSButton *order, *header;
@property NSTextField *location;
@property NSArray<NSString *> *names;
@property BOOL updating, complete;
- (void)render;
@end

#include <fnmatch.h>
#include "inventory_ui.inc"

@implementation Pane
- (void)inventory {
    [self activate];
    NSString *root = self.tab[@"dir"];
    NSDictionary *row = [[InventoryPanel new] run:root];
    if (row) {
        NSString *file = [root stringByAppendingPathComponent:row[@"path"]];
        [self go:file.stringByDeletingLastPathComponent];
        self.tab[@"filter"] = @"";
        self.tab[@"choice"] = file.lastPathComponent;
        [self change];
        [self.owner reviewSelection:row];
    } else [self render];
}
- (NSMutableDictionary *)panel { return self.owner.state[@"panels"][self.side]; }
- (NSMutableDictionary *)tab { return (NSMutableDictionary *)current_tab(self.owner.state, self.side); }
- (void)activate {
    self.owner.state[@"active"] = @(self.side);
    [self.owner persist];
}
- (void)change {
    [self activate];
    [self render];
}
- (void)go:(NSString *)path {
    if (!path.length) return;
    NSMutableDictionary *tab = self.tab;
    NSMutableArray *history = tab[@"history"];
    NSUInteger next = [tab[@"at"] unsignedIntegerValue] + 1;
    [history removeObjectsInRange:NSMakeRange(next, history.count-next)];
    [history addObject:path];
    if (history.count > 64) {
        [history removeObjectsInRange:NSMakeRange(0, history.count - 64)];
        next = history.count - 1;
    }
    tab[@"at"] = @(next);
    tab[@"dir"] = path;
    tab[@"scroll"] = @0;
    tab[@"choice"] = @"";
    [self change];
}
- (void)choose {
    NSOpenPanel *picker = [NSOpenPanel openPanel];
    picker.canChooseDirectories = YES;
    picker.canChooseFiles = NO;
    picker.directoryURL = [NSURL fileURLWithPath:self.tab[@"dir"]];
    if ([picker runModal] == NSModalResponseOK) [self go:picker.URL.path];
}
- (void)navigate:(NSButton *)sender {
    NSMutableDictionary *tab = self.tab;
    NSInteger index = [tab[@"at"] integerValue] + sender.tag;
    if (index < 0 || (NSUInteger)index >= [tab[@"history"] count]) return;
    tab[@"at"] = @(index);
    tab[@"dir"] = tab[@"history"][index];
    tab[@"choice"] = @"";
    tab[@"scroll"] = @0;
    [self change];
}
- (void)up { [self go:[self.tab[@"dir"] stringByDeletingLastPathComponent]]; }
- (void)addTab {
    [self position];
    NSMutableArray *tabs = self.panel[@"tabs"];
    [tabs addObject:tabAt(self.tab[@"dir"])];
    self.panel[@"index"] = @(tabs.count-1);
    [self change];
}
- (void)closeTab {
    NSMutableArray *tabs = self.panel[@"tabs"];
    NSInteger i = [self.panel[@"index"] integerValue];
    [tabs removeObjectAtIndex:i];
    if (!tabs.count) [tabs addObject:tabAt(NSHomeDirectory())];
    self.panel[@"index"] = @(MIN(i, (NSInteger)tabs.count-1));
    [self change];
}
- (void)switchTab { [self position]; self.panel[@"index"] = @(self.tabs.indexOfSelectedItem); [self change]; }
- (void)bookmark {
    for (Pane *pane in self.owner.sides) [pane position];
    NSMutableArray *marks = self.owner.state[@"marks"];
    if (![marks containsObject:self.tab[@"dir"]]) [marks addObject:self.tab[@"dir"]];
    [self activate];
    [self.owner refresh];
}
- (void)openMark {
    NSInteger i = self.marks.indexOfSelectedItem;
    if (i > 0) [self go:self.owner.state[@"marks"][i-1]];
}
- (void)reload { [self position]; [self change]; }
- (void)sort { [self position]; self.tab[@"reverse"] = @(![self.tab[@"reverse"] boolValue]); [self change]; }
- (void)controlTextDidChange:(NSNotification *)event {
    self.tab[@"filter"] = self.filter.stringValue;
    self.tab[@"scroll"] = @0;
    self.tab[@"choice"] = @"";
    [self change];
}
- (void)position {
    if (self.updating) return;
    if (NSApp.modalWindow && NSApp.modalWindow != self.owner.window) return;
    NSNumber *y = @(MAX(0.0, self.scroll.contentView.bounds.origin.y));
    if (![y isEqual:self.tab[@"scroll"]]) {
        self.tab[@"scroll"] = y;
        [self.owner persist];
    }
}
- (void)scrolled:(NSNotification *)note {
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(position) object:nil];
    [self performSelector:@selector(position) withObject:nil afterDelay:0.15 inModes:@[NSRunLoopCommonModes]];
}
- (void)connection {
    NSString *path = self.tab[@"dir"];
    NSDictionary *p = call(@{@"op":@"connection",@"path":path});
    if (p[@"error"]) { self.owner.notice.stringValue = p[@"error"]; return; }
    NSAlert *alert = [NSAlert new];
    alert.messageText = @"Koneksi lokal";
    alert.informativeText = report(p);
    NSTextField *alias = field(@"Alias lokasi");
    alias.stringValue = p[@"alias"] ?: path.lastPathComponent;
    NSButton *prod = [NSButton checkboxWithTitle:@"Produksi" target:nil action:nil];
    NSButton *write = [NSButton checkboxWithTitle:@"Izinkan tulis" target:nil action:nil];
    NSButton *online = [NSButton checkboxWithTitle:@"Tersambung" target:nil action:nil];
    prod.state = [p[@"production"] boolValue];
    write.enabled = p[@"root"] != nil;
    write.state = write.enabled && [p[@"writable"] boolValue];
    online.state = [p[@"online"] boolValue];
    NSStackView *form = stack(@[alias,prod,write,online],YES);
    form.frame = NSMakeRect(0,0,320,120);
    alert.accessoryView = form;
    [alert addButtonWithTitle:@"Batal"];
    [alert addButtonWithTitle:@"Simpan"];
    if (p[@"root"] && online.state) {
        [alert addButtonWithTitle:@"Uji koneksi"];
        if (write.state) [alert addButtonWithTitle:@"Uji tulis…"];
    }
    NSInteger more = alert.buttons.count;
    if (p[@"before"]) [alert addButtonWithTitle:@"Sisa sebelumnya"];
    NSInteger choice = [alert runModal] - NSAlertFirstButtonReturn;
    if (choice == more && p[@"before"]) {
        while (p[@"before"]) {
            p = call(@{@"op":@"connection", @"path":p[@"root"], @"before":p[@"before"]});
            NSAlert *page = [NSAlert new];
            page.messageText = @"Riwayat sisa uji";
            page.informativeText = p[@"error"] ?: report(p);
            [page addButtonWithTitle:@"Tutup"];
            if (p[@"before"]) [page addButtonWithTitle:@"Sisa sebelumnya"];
            if ([page runModal] != NSAlertSecondButtonReturn) break;
        }
        return;
    }
    if (choice < 1 || choice > 3) return;
    NSMutableDictionary *request = [@{@"path":p[@"root"] ?: path, @"uid":p[@"uid"], @"version":p[@"version"],
        @"name":[path isEqual:p[@"root"]] ? self.tab[@"choice"] : @""} mutableCopy];
    if (choice == 1) {
        [request addEntriesFromDictionary:@{@"op":@"configure",@"kind":@"local",@"alias":alias.stringValue,
            @"production":@(prod.state == NSControlStateValueOn),@"online":@(online.state == NSControlStateValueOn),
            @"writable":@(write.state == NSControlStateValueOn && (!prod.state || [p[@"production"] boolValue]))}];
    } else if (choice == 2) {
        [request addEntriesFromDictionary:@{@"op":@"probe", @"root":p[@"root"],
            @"path":path, @"name":self.tab[@"choice"]}];
    } else {
        request[@"op"] = @"trial";
        NSDictionary *plan = call(request);
        if (!plan[@"token"]) { self.owner.notice.stringValue = plan[@"error"]; return; }
        NSAlert *confirm = [NSAlert new];
        confirm.messageText = @"Uji tulis · 1 item";
        confirm.informativeText = [NSString stringWithFormat:@"%@\n%@\nBuat file unik, lanjutkan, baca balik dan hapus file tes.",
                                   badge(plan[@"profile"]),p[@"root"]];
        [confirm addButtonWithTitle:@"Batal"];
        [confirm addButtonWithTitle:@"Setujui uji tulis"];
        if (!approve(confirm,plan[@"profile"],request)) return;
        [request addEntriesFromDictionary:@{@"op":@"writeTest",@"approved":@YES,@"token":plan[@"token"]}];
    }
    NSDictionary *answer = call(request);
    [self.owner refresh];
    NSAlert *result = [NSAlert new];
    result.messageText = answer[@"error"] ?: (choice == 1 ? @"Koneksi tersimpan" : @"Hasil uji akses");
    result.informativeText = answer[@"error"] ? @"Tinjau ulang sebelum mencoba lagi." : report(answer);
    [result runModal];
}
- (void)render {
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(position) object:nil];
    self.updating = YES;
    NSMutableDictionary *tab = self.tab;
    [self.tabs removeAllItems];
    NSInteger n = 0;
    for (NSDictionary *item in self.panel[@"tabs"])
        [self.tabs addItemWithTitle:[NSString stringWithFormat:@"%ld · %@", ++n, [item[@"dir"] lastPathComponent]]];
    [self.tabs selectItemAtIndex:[self.panel[@"index"] integerValue]];
    [self.marks removeAllItems];
    [self.marks addItemWithTitle:@"Bookmark"];
    [self.marks addItemsWithTitles:self.owner.state[@"marks"]];
    NSDictionary *profile = call(@{@"op":@"connection",@"path":tab[@"dir"]});
    self.location.stringValue = [NSString stringWithFormat:@"%@ · %@",badge(profile),tab[@"dir"]];
    self.location.toolTip = tab[@"dir"];
    self.order.title = [tab[@"reverse"] boolValue] ? @"Z → A" : @"A → Z";
    if (![self.filter.stringValue isEqual:tab[@"filter"]]) self.filter.stringValue = tab[@"filter"];
    NSArray *items = [profile[@"online"] boolValue] ? [NSFileManager.defaultManager contentsOfDirectoryAtPath:tab[@"dir"] error:nil] : nil;
    self.complete = items != nil;
    if (!items) self.location.stringValue = [@"Daftar belum lengkap · " stringByAppendingString:self.location.stringValue];
    if ([tab[@"filter"] length]) items = [items filteredArrayUsingPredicate:
        [NSPredicate predicateWithBlock:^BOOL(NSString *name, __unused NSDictionary *bindings) {
            return [name localizedCaseInsensitiveContainsString:tab[@"filter"]];
        }]];
    items = [items sortedArrayUsingSelector:@selector(localizedStandardCompare:)];
    self.names = [tab[@"reverse"] boolValue] ? [items.reverseObjectEnumerator allObjects] : items;
    [self.table reloadData];
    [self.table deselectAll:nil];
    NSUInteger row = [self.names indexOfObject:tab[@"choice"]];
    if (self.names.count && row != NSNotFound)
        [self.table selectRowIndexes:[NSIndexSet indexSetWithIndex:row] byExtendingSelection:NO];
    [self.scroll.contentView scrollToPoint:NSMakePoint(0, [tab[@"scroll"] doubleValue])];
    [self.scroll reflectScrolledClipView:self.scroll.contentView];
    self.updating = NO;
}
- (NSInteger)numberOfRowsInTableView:(NSTableView *)table { return self.names.count; }
- (id)tableView:(NSTableView *)table objectValueForTableColumn:(NSTableColumn *)column row:(NSInteger)row {
    NSString *name = self.names[row];
    if ([column.identifier isEqual:@"name"]) return name;
    NSString *path = [self.tab[@"dir"] stringByAppendingPathComponent:name];
    NSDictionary *attr = [NSFileManager.defaultManager attributesOfItemAtPath:path error:nil];
    if (!attr) return @"Tidak tersedia";
    if ([attr.fileType isEqual:NSFileTypeDirectory]) return @"Folder";
    if (![attr.fileType isEqual:NSFileTypeRegular]) return @"Tidak didukung";
    return [NSByteCountFormatter stringFromByteCount:attr.fileSize countStyle:NSByteCountFormatterCountStyleFile];
}
- (void)select {
    if (self.updating) return;
    NSInteger i = self.table.selectedRow;
    NSString *name = i < 0 ? @"" : self.names[i];
    if ([self.tab[@"choice"] isEqual:name] && [self.owner.state[@"active"] integerValue] == self.side) return;
    self.tab[@"choice"] = name;
    [self activate];
}
- (void)tableViewSelectionDidChange:(NSNotification *)note { [self select]; }
- (void)openFolder {
    if (self.table.selectedRow < 0) return;
    NSString *path = [self.tab[@"dir"] stringByAppendingPathComponent:self.tab[@"choice"]];
    if ([[NSFileManager.defaultManager attributesOfItemAtPath:path error:nil].fileType isEqual:NSFileTypeDirectory])
        [self go:path];
}
- (id<NSPasteboardWriting>)tableView:(NSTableView *)table pasteboardWriterForRow:(NSInteger)row {
    NSPasteboardItem *item = [NSPasteboardItem new];
    [item setString:self.names[row] forType:@"org.blood.btfs.row"];
    return item;
}
- (NSDragOperation)tableView:(NSTableView *)table validateDrop:(id<NSDraggingInfo>)info
                 proposedRow:(NSInteger)row proposedDropOperation:(NSTableViewDropOperation)op {
    if (info.draggingSource != self.owner.sides[1-self.side].table) return NSDragOperationNone;
    [table setDropRow:-1 dropOperation:NSTableViewDropOn];
    self.header.title = [NSString stringWithFormat:@"Tujuan · %@ · %@", NSUserName(), [self.tab[@"dir"] lastPathComponent]];
    return NSDragOperationCopy;
}
- (BOOL)tableView:(NSTableView *)table acceptDrop:(id<NSDraggingInfo>)info row:(NSInteger)row
    dropOperation:(NSTableViewDropOperation)op {
    Pane *source = self.owner.sides[1-self.side];
    NSString *name = [info.draggingPasteboard stringForType:@"org.blood.btfs.row"];
    if (info.draggingSource != source.table || ![source.names containsObject:name]) return NO;
    [source.table selectRowIndexes:[NSIndexSet indexSetWithIndex:[source.names indexOfObject:name]] byExtendingSelection:NO];
    [source select];
    [self.owner performSelector:@selector(review) withObject:nil afterDelay:0 inModes:@[NSRunLoopCommonModes]];
    return YES;
}
- (void)tableView:(NSTableView *)table draggingSession:(NSDraggingSession *)session
    endedAtPoint:(NSPoint)point operation:(NSDragOperation)operation {
    [self.owner direction];
}
- (instancetype)initWithOwner:(Workspace *)owner side:(NSInteger)side {
    if (!(self = [super init])) return nil;
    _owner = owner;
    _side = side;
    _header = button(@"Lokal", self, @selector(activate));
    _tabs = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    _tabs.target = self;
    _tabs.action = @selector(switchTab);
    _marks = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    _marks.target = self;
    _marks.action = @selector(openMark);
    for (NSPopUpButton *menu in @[_tabs, _marks]) {
        [menu setContentCompressionResistancePriority:200 forOrientation:NSLayoutConstraintOrientationHorizontal];
        [menu.widthAnchor constraintLessThanOrEqualToConstant:165].active = YES;
    }
    _location = [NSTextField labelWithString:@""];
    _location.lineBreakMode = NSLineBreakByTruncatingMiddle;
    [_location setContentCompressionResistancePriority:200 forOrientation:NSLayoutConstraintOrientationHorizontal];
    _filter = [NSSearchField new];
    _filter.placeholderString = @"Filter nama";
    _filter.delegate = self;
    _order = button(@"A → Z", self, @selector(sort));
    _scroll = [NSScrollView new];
    _scroll.hasVerticalScroller = YES;
    _table = [NSTableView new];
    _table.usesAlternatingRowBackgroundColors = YES;
    _table.rowHeight = 23;
    _table.allowsMultipleSelection = NO;
    _table.dataSource = self;
    _table.delegate = self;
    _table.target = self;
    _table.action = @selector(select);
    _table.doubleAction = @selector(openFolder);
    [_table registerForDraggedTypes:@[@"org.blood.btfs.row"]];
    [_table setDraggingSourceOperationMask:NSDragOperationCopy forLocal:YES];
    for (NSString *key in @[@"name", @"size"]) {
        NSTableColumn *column = [[NSTableColumn alloc] initWithIdentifier:key];
        column.title = [key isEqual:@"name"] ? @"Nama" : @"Jenis / ukuran";
        column.width = [key isEqual:@"name"] ? 310 : 118;
        column.resizingMask = [key isEqual:@"name"] ? NSTableColumnAutoresizingMask : NSTableColumnNoResizing;
        [_table addTableColumn:column];
    }
    _scroll.documentView = _table;
    _scroll.contentView.postsBoundsChangedNotifications = YES;
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(scrolled:)
        name:NSViewBoundsDidChangeNotification object:_scroll.contentView];
    NSButton *back = button(@"Kembali", self, @selector(navigate:));
    NSButton *forward = button(@"Maju", self, @selector(navigate:));
    back.tag = -1;
    forward.tag = 1;
    _view = stack(@[stack(@[_header, _tabs, button(@"+ Tab", self, @selector(addTab)),
                        button(@"Tutup tab", self, @selector(closeTab))], NO),
                    stack(@[back, forward, button(@"Naik", self, @selector(up)),
                        button(@"Folder…", self, @selector(choose)), button(@"Muat ulang", self, @selector(reload))], NO),
                    stack(@[button(@"Koneksi…", self, @selector(connection)), button(@"Inventaris…",self,@selector(inventory)), _location], NO), stack(@[_filter, _order, _marks, button(@"Tandai", self, @selector(bookmark))], NO),
                    _scroll], YES);
    [_view.widthAnchor constraintGreaterThanOrEqualToConstant:420].active = YES;
    return self;
}
@end

@implementation Workspace
- (void)direction {
    int side = [self.state[@"active"] intValue];
    self.transferButton.title = side ? @"Salin ke kiri  ⌘K" : @"Salin ke kanan  ⌘K";
    for (Pane *pane in self.sides) pane.header.title = [NSString stringWithFormat:@"%@ · %@",
        pane.side == side ? @"Aktif" : @"Lokal", NSUserName()];
}
- (void)persist {
    // Drop old navigation only, never the current location or favorites.
    while ([NSJSONSerialization dataWithJSONObject:self.state options:0 error:nil].length > 60000) {
        BOOL trimmed = NO;
        for (NSDictionary *panel in self.state[@"panels"]) {
            for (NSMutableDictionary *tab in panel[@"tabs"]) {
                NSMutableArray *history = tab[@"history"];
                NSUInteger at = [tab[@"at"] unsignedIntegerValue];
                if (history.count <= 1) continue;
                if (at) {
                    [history removeObjectAtIndex:0];
                    tab[@"at"] = @(at-1);
                } else [history removeLastObject];
                trimmed = YES;
            }
        }
        if (!trimmed) break;
    }
    NSDictionary *answer = call(@{@"op":@"save", @"v":self.version, @"state":self.state});
    if (!answer[@"v"]) {
        self.notice.stringValue = answer[@"error"] ?: @"Buka ulang panel.";
        self.transferButton.enabled = NO;
        return;
    }
    self.version = answer[@"v"];
    if (!self.transferButton.enabled) self.notice.stringValue = @"Pilihan tersimpan.";
    self.transferButton.enabled = YES;
    [self direction];
}
- (void)refresh {
    for (Pane *pane in self.sides) [pane render];
    [self.favorites removeAllItems];
    [self.favorites addItemWithTitle:@"Pasangan favorit"];
    for (NSDictionary *pair in self.state[@"pairs"]) {
        NSArray *dirs = pair[@"dirs"];
        [self.favorites addItemWithTitle:[NSString stringWithFormat:@"%ld · %@ %@ %@",
            self.favorites.numberOfItems, [dirs[0] lastPathComponent],
            [pair[@"active"] intValue] ? @"←" : @"→", [dirs[1] lastPathComponent]]];
    }
    [self direction];
}
- (void)swap {
    for (Pane *pane in self.sides) [pane position];
    [self.state[@"panels"] exchangeObjectAtIndex:0 withObjectAtIndex:1];
    self.state[@"active"] = @(![self.state[@"active"] boolValue]);
    [self persist];
    [self refresh];
}
- (void)favorite {
    for (Pane *pane in self.sides) [pane position];
    NSDictionary *pair = @{@"dirs":@[self.sides[0].tab[@"dir"], self.sides[1].tab[@"dir"]],
                           @"active":self.state[@"active"]};
    if (![self.state[@"pairs"] containsObject:pair]) [self.state[@"pairs"] addObject:pair];
    [self persist];
    [self refresh];
}
- (void)restorePair {
    NSInteger i = self.favorites.indexOfSelectedItem;
    if (!i) return;
    NSDictionary *pair = self.state[@"pairs"][i-1];
    for (Pane *pane in self.sides) {
        NSMutableDictionary *panel = pane.panel;
        panel[@"tabs"][[panel[@"index"] integerValue]] = tabAt(pair[@"dirs"][pane.side]);
    }
    self.state[@"active"] = pair[@"active"];
    [self persist];
    [self refresh];
}
- (void)tick {
    NSDictionary *reply = call(@{@"op":@"drawer"});
    if (reply[@"session"]) self.sessionEnd = [reply[@"session"] intValue];
    if (self.sessionEnd) {
        // Cancel nested pickers and approval cards first. The next tick
        // then ends the outer panel without sending another mutation.
        if (NSApp.modalWindow) [NSApp abortModal];
        return;
    }
    NSString *text = [reply[@"lines"] componentsJoinedByString:@"\n"];
    if (reply[@"error"]) text = reply[@"error"];
    if (![text length]) text = @"Belum ada salinan lokal.";
    if (![self.drawer.string isEqual:text]) self.drawer.string = text;
}
- (void)review { [self reviewSelection:nil]; }
- (void)reviewSelection:(NSDictionary *)row {
    // Flush deferred navigation before requesting the versioned snapshot.
    for (Pane *pane in self.sides) [pane position];
    Pane *source = self.sides[[self.state[@"active"] intValue]];
    if (!self.transferButton.enabled || !self.sides[0].complete || !self.sides[1].complete ||
        source.table.selectedRow < 0) {
        self.notice.stringValue = @"Periksa kedua folder dan pilih satu file.";
        return;
    }
    NSDictionary *reply = call(@{@"op":@"preview", @"v":self.version});
    NSDictionary *p = reply[@"plan"];
    if (!p) {
        self.notice.stringValue = reply[@"error"] ?: @"Tinjau ulang.";
        return;
    }
    NSAlert *alert = [NSAlert new];
    if (row) {
        NSArray *revision = @[@[row[@"device"],row[@"inode"],row[@"mode"],row[@"uid"],row[@"gid"]],
            row[@"size"],row[@"time"],row[@"mt"],row[@"ct"],row[@"ns"]];
        if (![revision isEqual:p[@"source"]]) {
            self.notice.stringValue = @"Pilihan berubah. Cari dan tinjau ulang.";
            source.tab[@"choice"] = @"";
            [source render];
            return;
        }
    }
    alert.messageText = [p[@"side"] boolValue] ? @"Salin ke kiri" : @"Salin ke kanan";
    alert.informativeText = [NSString stringWithFormat:
        @"Lokal · UID %@ · %@ → %@\n%@/%@\n→ %@/%@\n\n"
        "%@ · 1 file · %@ byte · 0 folder\n"
        "1 tujuan wajib · 1 baru · 0 dilewati · %lu konflik\n"
        "Simpan dengan nama baru · tanpa timpa atau hapus · sumber tetap\n"
        "Baca sumber dan tulis tujuan diizinkan · worker BTFS\n"
        "Ruang akhir dan puncak %@ byte · bebas %@ byte · margin 0\n"
        "1 tulis, 2 baca termasuk baca balik SHA256 · tanpa staging tambahan\n"
        "Jaringan 0 byte · API 0 · biaya lokal belum diketahui\n"
        "Laptop tetap aktif · tanpa jadwal, batas laju atau lanjut otomatis\n%@",
        p[@"uid"],badge(p[@"sourcePolicy"]),badge(p[@"targetPolicy"]),p[@"from"],p[@"name"],p[@"to"],p[@"result"],
        row ? @"Subset inventaris yang ditinjau" : @"Pilihan lengkap",p[@"size"],
        (unsigned long)[p[@"conflicts"] count],p[@"size"],reply[@"free"],reply[@"error"] ?: @""];
    [alert addButtonWithTitle:@"Batal"];
    if (reply[@"token"]) [alert addButtonWithTitle:@"Setujui salinan"];
    if (!reply[@"token"]) { [alert runModal]; return; }
    NSMutableDictionary *request = [@{@"op":@"confirm", @"token":reply[@"token"], @"v":self.version} mutableCopy];
    if (!approve(alert,p[@"targetPolicy"],request)) return;
    NSDictionary *answer = call(request);
    self.notice.stringValue = answer[@"error"] ?: @"Lihat hasil di laci.";
    [self tick];
}
- (void)windowWillClose:(NSNotification *)note {
    for (Pane *pane in self.sides) [pane position];
    [NSApp stopModal];
}
- (int)run {
    NSDictionary *reply = call(@{@"op":@"load"});
    self.version = reply[@"v"];
    if (!self.version) return reply[@"session"] ? [reply[@"session"] intValue] : 1;
    self.state = reply[@"state"];
    if (!self.state) {
        NSMutableArray *panels = [NSMutableArray new];
        for (int i = 0; i < 2; i++)
            [panels addObject:[@{@"index":@0, @"tabs":[@[tabAt(NSHomeDirectory())] mutableCopy]} mutableCopy]];
        self.state = [@{@"active":@0, @"panels":panels, @"marks":[NSMutableArray new],
                        @"pairs":[NSMutableArray new]} mutableCopy];
    }
    self.window = [[NSPanel alloc] initWithContentRect:NSMakeRect(0, 0, 1040, 650)
        styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskResizable
        backing:NSBackingStoreBuffered defer:NO];
    self.window.title = @"BTFS · Salin lokal";
    self.window.delegate = self;
    self.window.contentMinSize = NSMakeSize(930, 490);
    self.window.releasedWhenClosed = NO;
    self.sides = @[[[Pane alloc] initWithOwner:self side:0], [[Pane alloc] initWithOwner:self side:1]];
    NSSplitView *split = [NSSplitView new];
    split.vertical = YES;
    split.dividerStyle = NSSplitViewDividerStyleThin;
    for (Pane *pane in self.sides) [split addArrangedSubview:pane.view];
    self.favorites = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    self.favorites.target = self;
    self.favorites.action = @selector(restorePair);
    [self.favorites.widthAnchor constraintLessThanOrEqualToConstant:280].active = YES;
    [self.favorites setContentCompressionResistancePriority:200 forOrientation:NSLayoutConstraintOrientationHorizontal];
    self.transferButton = button(@"Salin", self, @selector(review));
    self.transferButton.keyEquivalent = @"k";
    self.transferButton.keyEquivalentModifierMask = NSEventModifierFlagCommand;
    self.transferButton.bezelColor = NSColor.systemTealColor;
    self.notice = [NSTextField labelWithString:@"Pilih satu file atau seret ke panel lain untuk meninjau."];
    NSScrollView *results = [NSTextView scrollableTextView];
    self.drawer = results.documentView;
    self.drawer.editable = NO;
    self.drawer.font = [NSFont systemFontOfSize:13];
    [results.heightAnchor constraintEqualToConstant:78].active = YES;
    NSStackView *content = stack(@[stack(@[button(@"Tukar panel",self,@selector(swap)),
        button(@"Simpan pasangan",self,@selector(favorite)),self.favorites],NO), split,
        stack(@[self.transferButton,self.notice],NO), [NSTextField labelWithString:@"Laci · 30 salinan terbaru"],results],YES);
    NSView *root = self.window.contentView;
    content.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:content];
    [NSLayoutConstraint activateConstraints:@[
        [content.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:16],
        [content.trailingAnchor constraintEqualToAnchor:root.trailingAnchor constant:-16],
        [content.topAnchor constraintEqualToAnchor:root.topAnchor constant:16],
        [content.bottomAnchor constraintEqualToAnchor:root.bottomAnchor constant:-16]]];
    [self refresh];
    [self tick];
    if (self.sessionEnd) return self.sessionEnd;
    [self.window center];
    [self.window layoutIfNeeded];
    [split setPosition:split.bounds.size.width/2 ofDividerAtIndex:0];
    self.timer = [NSTimer timerWithTimeInterval:0.5 target:self selector:@selector(tick) userInfo:nil repeats:YES];
    [NSRunLoop.currentRunLoop addTimer:self.timer forMode:NSModalPanelRunLoopMode];
    [NSApp runModalForWindow:self.window];
    [self.timer invalidate];
    [self.window orderOut:nil];
    return self.sessionEnd;
}
@end

int32_t btfs_panels(void) {
    @autoreleasepool { return [[Workspace new] run]; }
}
