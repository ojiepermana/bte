// Panel sends opaque selection IDs. Only the worker sees OAuth credentials.
static NSDictionary *siteMessage(NSDictionary *body) {
    NSData *data = [NSJSONSerialization dataWithJSONObject:body options:0 error:NULL];
    const char *reply = send_site(data.bytes, data.length);
    if (reply) {
        NSData *json = [NSData dataWithBytes:reply length:strlen(reply)];
        id value = [NSJSONSerialization JSONObjectWithData:json options:0 error:NULL];
        if ([value isKindOfClass:NSDictionary.class]) return value;
    }
    return @{@"error":@"worker"};
}

static NSDictionary *siteOperation(NSDictionary *body) {
    NSDictionary *answer = siteMessage(body);
    NSString *ticket = answer[@"ticket"];
    if (!ticket) return answer;
    NSAlert *wait = [NSAlert new];
    wait.messageText = [body[@"action"] isEqual:@"login"] ? @"Lanjutkan di browser sistem" : @"Memeriksa Dropbox";
    wait.informativeText = @"Worker memeriksa akses. Menutup panel ini tidak membatalkan permintaan.";
    [wait addButtonWithTitle:@"Tutup"];
    __block NSDictionary *result = nil;
    NSTimer *timer = [NSTimer timerWithTimeInterval:0.25 repeats:YES block:^(NSTimer *tick) {
        NSDictionary *status = siteMessage(@{@"action":@"poll", @"ticket":ticket});
        if (![status[@"pending"] boolValue]) {
            result = status;
            [NSApp stopModal];
        }
    }];
    [NSRunLoop.mainRunLoop addTimer:timer forMode:NSModalPanelRunLoopMode];
    [wait runModal];
    [timer invalidate];
    [wait.window orderOut:nil];
    return result;
}

static void siteNotice(NSDictionary *reply) {
    if (!reply) return;
    NSAlert *alert = [NSAlert new];
    NSString *error = reply[@"error"];
    if (error) {
        alert.messageText = @"Periksa akun Dropbox";
        alert.informativeText = @{
            @"configuration":@"Kunci aplikasi Dropbox belum tersedia.",
            @"duplicate":@"Akun sudah ada. Pilih akun itu lalu masuk kembali.",
            @"login":@"Akses diperlukan. Masuk kembali dengan akun semula.",
            @"account":@"Akun berbeda. Pilih akun semula di browser.",
            @"revoke":@"Akses lokal sudah dihapus. Cabut izin dari pengaturan Dropbox.",
            @"cleanup":@"Penghapusan akses belum tuntas. Periksa Keychain.",
            @"busy":@"Akun ini sedang diperiksa. Tunggu lalu coba kembali.",
            @"alias":@"Isi nama akun sampai 64 karakter.",
            @"selection":@"Pilih berkas atau buka satu folder.",
            @"stale":@"Pilihan berubah. Muat daftar berkas kembali."
        }[error] ?: @"Periksa koneksi dan status worker lalu coba kembali.";
    } else {
        NSMutableArray *messages = [NSMutableArray new];
        for (NSDictionary *job in reply[@"jobs"]) {
            NSString *status = job[@"status"];
            NSString *reason = [status isEqual:@"started"] ? @"Dimulai" :
                [status isEqual:@"denied"] ? @"Dropbox menolak akses. Periksa izin berkas lalu coba lagi." :
                [status isEqual:@"unavailable"] ? @"Metadata belum tersedia. Coba lagi nanti." :
                [status isEqual:@"changed"] ? @"Identitas belum cocok. Bagian tersimpan. Pilih versi baru di folder terpisah." :
                [status isEqual:@"occupied"] ? @"Nama terpakai. Pilih folder lain." : @"Periksa sumber dan folder.";
            [messages addObject:[NSString stringWithFormat:@"%@ · %@", job[@"job"], reason]];
        }
        alert.messageText = reply[@"revoked"] ? @"Izin dicabut" : reply[@"disconnected"] ? @"Akun diputus" :
            messages.count ? @"Hasil pemeriksaan berkas" : @"Akun tersambung";
        alert.informativeText = [messages componentsJoinedByString:@"\n"];
    }
    [alert addButtonWithTitle:@"Tutup"];
    [alert runModal];
}

static void browseSite(NSNumber *account) {
    NSDictionary *request = @{@"action":@"list", @"account":account};
    while (true) {
        NSDictionary *page = siteOperation(request);
        if (!page || page[@"error"]) { siteNotice(page); return; }
        NSArray *entries = page[@"entries"];
        NSAlert *alert = [NSAlert new];
        alert.messageText = @"Berkas Dropbox";
        alert.informativeText = entries.count ? @"Pilih beberapa berkas atau satu folder. Gunakan folder tujuan lain untuk versi baru." :
            @"Tidak ada berkas yang dapat diunduh di halaman ini.";
        NSScrollView *scroll = [[NSScrollView alloc] initWithFrame:NSMakeRect(0, 0, 460, 240)];
        scroll.hasVerticalScroller = YES;
        NSView *rows = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 440, MAX(240, entries.count * 32))];
        NSMutableArray<NSButton *> *checks = [NSMutableArray new];
        for (NSDictionary *item in entries) {
            NSString *name = item[@"name"];
            if ([item[@"folder"] boolValue]) name = [@"Folder · " stringByAppendingString:name];
            NSButton *check = [NSButton checkboxWithTitle:name target:nil action:nil];
            check.frame = NSMakeRect(0, rows.frame.size.height - (checks.count + 1) * 32, 438, 30);
            [checks addObject:check];
            [rows addSubview:check];
        }
        scroll.documentView = rows;
        [rows scrollPoint:NSMakePoint(0, rows.frame.size.height - 240)];
        alert.accessoryView = scroll;
        [alert addButtonWithTitle:@"Pilih"];
        [alert addButtonWithTitle:@"Tutup"];
        if ([page[@"more"] boolValue]) [alert addButtonWithTitle:@"Berikutnya"];
        NSModalResponse response = [alert runModal];
        if (response == NSAlertThirdButtonReturn) {
            request = @{@"action":@"list", @"account":account, @"page":page[@"page"]};
            continue;
        }
        if (response != NSAlertFirstButtonReturn) return;
        NSMutableArray *selected = [NSMutableArray new];
        for (NSUInteger i = 0; i < checks.count; ++i)
            if (checks[i].state == NSControlStateValueOn) [selected addObject:@(i)];
        if (!selected.count) return;
        if (selected.count == 1 && [entries[[selected[0] unsignedIntegerValue]][@"folder"] boolValue]) {
            request = @{@"action":@"list", @"account":account, @"page":page[@"page"], @"index":selected[0]};
            continue;
        }
        NSOpenPanel *folder = [NSOpenPanel openPanel];
        folder.canChooseDirectories = YES;
        folder.canChooseFiles = NO;
        folder.canCreateDirectories = YES;
        folder.prompt = @"Unduh di sini";
        if ([folder runModal] == NSModalResponseOK)
            siteNotice(siteOperation(@{@"action":@"get", @"account":account, @"page":page[@"page"],
                                       @"indices":selected, @"folder":folder.URL.path}));
        return;
    }
}

int32_t bdsm_site(void) {
    @autoreleasepool {
        NSDictionary *result = siteMessage(@{@"action":@"accounts"});
        if (result[@"error"]) { siteNotice(result); return 0; }
        NSArray *accounts = result[@"accounts"];
        NSAlert *alert = [NSAlert new];
        alert.messageText = @"Site Manager";
        alert.icon = [NSImage imageNamed:NSImageNameFolder];
        alert.informativeText = [result[@"configured"] boolValue] ?
            @"Dropbox · dropbox.com · Integrasi resmi · Baca saja · Maksimal 8 koneksi" :
            @"Dropbox · dropbox.com · Kunci aplikasi belum tersedia. Bantuan browser tetap tersedia.";
        NSView *form = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 480, 106)];
        NSPopUpButton *choice = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(0, 70, 480, 30)];
        choice.accessibilityLabel = @"Akun Dropbox";
        for (NSDictionary *account in accounts) {
            NSString *status = [account[@"busy"] boolValue] ? @"Memeriksa" :
                [account[@"access"] boolValue] ? @"Tersambung" : @"Perlu login";
            [choice addItemWithTitle:[NSString stringWithFormat:@"%@ · %@ · %@", account[@"alias"], account[@"account"], status]];
        }
        if (!accounts.count) [choice addItemWithTitle:@"Belum ada akun"];
        [form addSubview:choice];
        NSPopUpButton *actions = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(0, 36, 480, 30)];
        actions.accessibilityLabel = @"Tindakan Site";
        [actions addItemsWithTitles:@[@"Pilih berkas", @"Lanjutkan semua termasuk yang dijeda",
                                      @"Masuk kembali", @"Putuskan akun", @"Tambah akun"]];
        if (!accounts.count) [actions selectItemAtIndex:4];
        [form addSubview:actions];
        NSTextField *alias = entry(form, @"Akun baru", @"", 2);
        alias.placeholderString = @"Nama untuk akun baru";
        alert.accessoryView = form;
        [alert addButtonWithTitle:@"Lanjut"];
        [alert addButtonWithTitle:@"Tutup"];
        [alert addButtonWithTitle:@"Bantuan browser"];
        NSModalResponse response = [alert runModal];
        if (response == NSAlertThirdButtonReturn) {
            NSAlert *help = [NSAlert new];
            help.messageText = @"Site tanpa API";
            help.informativeText = @"Selesaikan login di browser. Gunakan Kelola untuk tautan asli yang masih sah. Jika hanya sesi browser yang berfungsi, lanjutkan di browser.";
            NSView *view = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 480, 32)];
            NSTextField *page = entry(view, @"Halaman", @"https://", 2);
            help.accessoryView = view;
            [help addButtonWithTitle:@"Buka halaman sumber"];
            [help addButtonWithTitle:@"Tutup"];
            if ([help runModal] == NSAlertFirstButtonReturn) {
                NSURL *url = public_url(page.stringValue);
                if (!testing && [url.scheme isEqual:@"https"]) [NSWorkspace.sharedWorkspace openURL:url];
            }
        } else if (response == NSAlertFirstButtonReturn) {
            NSInteger action = actions.indexOfSelectedItem;
            if (action == 4) siteNotice(siteOperation(@{@"action":@"login", @"alias":alias.stringValue}));
            else if (!accounts.count) siteNotice(@{@"error":@"login"});
            else {
                NSNumber *key = accounts[choice.indexOfSelectedItem][@"account"];
                if (!action) browseSite(key);
                else if (action == 3) {
                    NSAlert *confirm = [NSAlert new];
                    confirm.messageText = @"Putuskan akun Dropbox?";
                    confirm.informativeText = @"Berkas dan bagian lokal tetap tersimpan. Pekerjaan menunggu akun ini.";
                    [confirm addButtonWithTitle:@"Batal"];
                    [confirm addButtonWithTitle:@"Putus lokal"];
                    [confirm addButtonWithTitle:@"Putus dan cabut izin"];
                    NSModalResponse answer = [confirm runModal];
                    if (answer == NSAlertSecondButtonReturn || answer == NSAlertThirdButtonReturn)
                        siteNotice(siteOperation(@{@"action":answer == NSAlertSecondButtonReturn ? @"disconnect" : @"revoke",
                                                   @"account":key}));
                } else siteNotice(siteOperation(@{@"action":action == 1 ? @"resume" : @"login", @"account":key}));
            }
        }
        return bdsm_client(STATUS, -1);
    }
}
