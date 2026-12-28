// Included by panels.m to share the private panel IPC and approval controls.
@interface InventoryPanel : NSObject <NSTableViewDataSource,NSTableViewDelegate,NSWindowDelegate>
@property NSPanel *window;
@property NSTableView *table;
@property NSMutableArray *rows;
@property NSArray *visible;
@property NSDictionary *page, *rowToCopy;
@property NSTextField *status, *total, *name, *pattern, *minimum, *since, *target;
@property NSPopUpButton *kind;
@property NSButton *recursive, *all, *more, *cancel, *make, *rename, *remove;
@property NSString *root;
@property BOOL scanning;
@end

@implementation InventoryPanel
- (NSInteger)numberOfRowsInTableView:(NSTableView *)table { return _visible.count; }
- (id)tableView:(NSTableView *)table objectValueForTableColumn:(NSTableColumn *)column row:(NSInteger)i {
    NSDictionary *item = _visible[i];
    if ([column.identifier isEqual:@"time"] && item[@"time"])
        return [NSDateFormatter localizedStringFromDate:[NSDate dateWithTimeIntervalSince1970:[item[@"time"] doubleValue]]
            dateStyle:NSDateFormatterShortStyle timeStyle:NSDateFormatterShortStyle];
    return item[column.identifier];
}
- (NSDictionary *)one {
    return _table.numberOfSelectedRows == 1 ? _visible[_table.selectedRow] : nil;
}
- (void)tableViewSelectionDidChange:(NSNotification *)notification { [self updateSelection]; }
- (void)updateSelection {
    NSMutableSet *paths = [NSMutableSet new];
    [_table.selectedRowIndexes enumerateIndexesUsingBlock:^(NSUInteger i, BOOL *stop) {
        if (i < self.visible.count) [paths addObject:self.visible[i][@"path"]];
    }];
    unsigned long long bytes = 0;
    NSUInteger count = 0;
    for (NSDictionary *row in _rows) {
        if (![row[@"kind"] isEqual:@"File"]) continue;
        NSString *path = row[@"path"];
        while (path.length && ![paths containsObject:path]) path = path.stringByDeletingLastPathComponent;
        if (path.length) { bytes += [row[@"size"] unsignedLongLongValue]; count++; }
    }
    _total.stringValue = [NSString stringWithFormat:@"%lu pilihan · %lu file diketahui · %llu byte",paths.count,count,bytes];
    _remove.enabled = _rename.enabled = _make.enabled && self.one != nil;
}
- (void)filter {
    NSMutableSet *keep = [NSMutableSet new];
    [_table.selectedRowIndexes enumerateIndexesUsingBlock:^(NSUInteger i, BOOL *stop) {
        if (i < self.visible.count) [keep addObject:self.visible[i][@"path"]];
    }];
    NSMutableArray *visible = [NSMutableArray new];
    NSMutableIndexSet *selection = [NSMutableIndexSet new];
    for (NSDictionary *row in _rows) {
        NSString *path = row[@"path"], *leaf = path.lastPathComponent;
        if (!row[@"issue"] && ((_name.stringValue.length && ![leaf localizedCaseInsensitiveContainsString:_name.stringValue]) ||
            (_pattern.stringValue.length && fnmatch(_pattern.stringValue.UTF8String,leaf.UTF8String,0)) ||
            (_kind.indexOfSelectedItem && ![row[@"kind"] isEqual:_kind.titleOfSelectedItem]) ||
            [row[@"size"] longLongValue] < _minimum.stringValue.longLongValue ||
            (_since.stringValue.length && [row[@"time"] doubleValue] < _since.doubleValue))) continue;
        if ([keep containsObject:path]) [selection addIndex:visible.count];
        [visible addObject:row];
    }
    _visible = visible;
    [_table reloadData];
    [_table selectRowIndexes:selection byExtendingSelection:NO];
    [self updateSelection];
}
- (void)receive:(NSDictionary *)reply {
    _page = reply;
    for (NSMutableDictionary *row in reply[@"rows"]) {
        if (row[@"conflict"]) row[@"issue"] = [@"Bentrok dengan " stringByAppendingString:row[@"conflict"]];
        [_rows addObject:row];
    }
    BOOL complete = [reply[@"complete"] boolValue];
    _more.enabled = _cancel.enabled = [reply[@"more"] boolValue];
    _all.enabled = complete;
    NSDictionary *p = reply[@"profile"];
    _make.enabled = complete && p[@"root"] && [p[@"writable"] boolValue];
    _status.stringValue = [NSString stringWithFormat:@"%@ · UID %@ · %@ · %@ · halaman %@ · %@ %@",
        badge(p),p[@"uid"] ?: @"?",_root,_scanning ? @"Rekursif" : @"Folder ini",reply[@"page"] ?: @"?",
        complete ? @"Lengkap" : [reply[@"checking"] boolValue] ? @"Parsial, memeriksa revisi" : @"Parsial",reply[@"reason"] ?: reply[@"error"] ?: @""];
    _status.toolTip = _status.stringValue;
    [self filter];
}
- (void)search {
    [_table deselectAll:nil];
    _rows = [NSMutableArray new];
    _scanning = _recursive.state == NSControlStateValueOn;
    [self receive:call(@{@"op":@"scan",@"path":_root,@"page":@1,@"recursive":@(_scanning)})];
}
- (void)advance:(id)sender {
    [self receive:call(@{@"op":sender == _more ? @"page" : @"cancel",@"id":_page[@"id"],
        @"page":@([_page[@"page"] integerValue]+1)})];
}
- (void)choose:(id)sender {
    if (sender != _all || _all.enabled) [_table selectAll:nil];
}
- (void)info:(NSString *)text {
    NSAlert *alert = [NSAlert new];
    alert.messageText = text;
    [alert runModal];
}
- (void)inspect:(NSButton *)sender {
    NSDictionary *row = self.one;
    if (!row[@"kind"] || !_page[@"id"]) { [self info:@"Pilih satu item."]; return; }
    NSString *masked = [@"…/" stringByAppendingString:row[@"path"]];
    if (sender.tag == 1) {
        [NSPasteboard.generalPasteboard clearContents];
        [NSPasteboard.generalPasteboard setString:masked forType:NSPasteboardTypeString];
    } else if (sender.tag == 2) {
        if (![row[@"kind"] isEqual:@"File"] || [row[@"size"] longLongValue] > (64LL << 20)) {
            [self info:@"Checksum interaktif tersedia untuk file biasa hingga 64 MiB."];
            return;
        }
        NSDictionary *r = call(@{@"op":@"digest",@"id":_page[@"id"],@"path":row[@"path"]});
        [self info:r[@"sha256"] ?: r[@"error"]];
    } else if (sender.tag == 3) {
        if (![row[@"kind"] isEqual:@"File"] || row[@"issue"]) { [self info:@"Pilih file biasa."]; return; }
        _rowToCopy = row;
        [self close];
    } else [self info:[NSString stringWithFormat:@"%@ · %@ · UID %@ · mode %o · %@ byte · %@",
        masked,row[@"kind"],row[@"uid"],[row[@"mode"] intValue],row[@"size"],
        [NSDate dateWithTimeIntervalSince1970:[row[@"time"] doubleValue]]]];
}
- (void)change:(id)sender {
    NSString *action = sender == _make ? @"mkdir" : sender == _remove ? @"delete" : @"rename";
    NSString *path = sender == _make ? @"" : self.one[@"path"];
    if (!path || !_page[@"id"]) return;
    NSDictionary *plan = call(@{@"op":@"prepareFile",@"id":_page[@"id"],@"action":action,
        @"path":path,@"name":_target.stringValue});
    if (!plan[@"token"]) { [self info:plan[@"error"]]; return; }
    NSDictionary *p = plan[@"profile"];
    NSAlert *alert = [NSAlert new];
    alert.messageText = [sender title];
    alert.informativeText = [NSString stringWithFormat:@"%@ · UID %@\n%@/%@\n%@ item · %@ byte\n%@",
        badge(p),p[@"uid"],plan[@"root"],path,plan[@"count"],plan[@"bytes"],
        sender == _remove ? plan[@"recovery"] : plan[@"name"]];
    [alert addButtonWithTitle:@"Batal"];
    [alert addButtonWithTitle:sender == _remove ? @"Hapus permanen" : @"Setujui"];
    NSMutableDictionary *r = [@{@"op":@"applyFile",@"id":_page[@"id"],@"token":plan[@"token"],
        @"approved":@YES,@"delete":@(sender == _remove)} mutableCopy];
    if (!approve(alert,p,r)) return;
    NSDictionary *reply = call(r);
    if (!reply[@"done"]) [self info:reply[@"error"]];
    [self search];
}
- (void)close { [NSApp stopModal]; }
- (BOOL)windowShouldClose:(NSWindow *)sender { [self close]; return NO; }
- (NSDictionary *)run:(NSString *)root {
    _root = root;
    _window = [[NSPanel alloc] initWithContentRect:NSMakeRect(0,0,880,510)
        styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable backing:NSBackingStoreBuffered defer:NO];
    _window.title = @"Inventaris lokal";
    _window.delegate = self;
    _recursive = [NSButton checkboxWithTitle:@"Rekursif" target:nil action:nil];
    _recursive.state = NSControlStateValueOn;
    _name = field(@"Nama");
    _pattern = field(@"Pola (*.txt)");
    _minimum = field(@"Byte minimal");
    _since = field(@"Sejak (detik Unix)");
    _target = field(@"Nama baru");
    _kind = [NSPopUpButton new];
    [_kind addItemsWithTitles:@[@"Semua jenis",@"File",@"Folder"]];
    _status = [NSTextField wrappingLabelWithString:@""];
    _total = [NSTextField labelWithString:@""];
    _table = [NSTableView new];
    _table.allowsMultipleSelection = YES;
    _table.dataSource = self;
    _table.delegate = self;
    for (NSArray *spec in @[@[@"path",@"Path relatif",@275],@[@"kind",@"Jenis",@70],@[@"size",@"Byte",@96],
            @[@"time",@"Diubah",@140],@[@"issue",@"Pengecualian",@220]]) {
        NSTableColumn *column = [[NSTableColumn alloc] initWithIdentifier:spec[0]];
        column.title = spec[1];
        column.width = [spec[2] doubleValue];
        [_table addTableColumn:column];
    }
    NSScrollView *scroll = [NSScrollView new];
    scroll.documentView = _table;
    scroll.hasVerticalScroller = scroll.hasHorizontalScroller = YES;
    _more = button(@"Berikutnya",self,@selector(advance:));
    _cancel = button(@"Batal pencarian",self,@selector(advance:));
    _all = button(@"Pilih semua hasil",self,@selector(choose:));
    _make = button(@"Buat folder",self,@selector(change:));
    _rename = button(@"Ubah nama",self,@selector(change:));
    _remove = button(@"Hapus",self,@selector(change:));
    NSMutableArray *tools = [NSMutableArray new];
    for (NSString *title in @[@"Atribut",@"Salin path tersamarkan",@"SHA256",@"Tinjau Salin"]) {
        NSButton *item = button(title,self,@selector(inspect:));
        item.tag = tools.count;
        [tools addObject:item];
    }
    NSStackView *view = stack(@[_status,stack(@[_recursive,button(@"Cari",self,@selector(search)),_more,_cancel],NO),
        stack(@[_name,_pattern,_kind,_minimum,_since,button(@"Filter",self,@selector(filter))],NO),scroll,
        stack(@[button(@"Pilih terlihat",self,@selector(choose:)),_all,_total],NO),stack(tools,NO),
        stack(@[_target,_make,_rename,_remove,button(@"Tutup",self,@selector(close))],NO)],YES);
    NSView *content = _window.contentView;
    view.translatesAutoresizingMaskIntoConstraints = NO;
    [content addSubview:view];
    [NSLayoutConstraint activateConstraints:@[
        [view.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:16],
        [view.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-16],
        [view.topAnchor constraintEqualToAnchor:content.topAnchor constant:16],
        [view.bottomAnchor constraintEqualToAnchor:content.bottomAnchor constant:-16]]];
    [self search];
    [_window center];
    [NSApp runModalForWindow:_window];
    [_window orderOut:nil];
    return _rowToCopy;
}
@end
