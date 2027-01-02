#import <AppKit/AppKit.h>
#import "public.h"

extern int64_t bdsm_field(int32_t index);

static NSTextField *entry(NSView *view, NSString *label, NSString *value, int y) {
    NSTextField *title = [NSTextField labelWithString:label];
    title.frame = NSMakeRect(0, y, 85, 24);
    [view addSubview:title];
    NSTextField *input = [NSTextField textFieldWithString:value];
    input.frame = NSMakeRect(90, y, 390, 24);
    input.accessibilityLabel = label;
    [view addSubview:input];
    return input;
}

static void review(NSString *line) {
    NSAlert *panel = [NSAlert new];
    panel.messageText = @"Tinjau unduhan";
    NSView *form = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 480, 200)];
    NSTextField *source = entry(form, @"Sumber", line, 170);
    NSString *suggestion = public_url(line).lastPathComponent;
    NSTextField *name = entry(form, @"Nama", suggestion.length ? suggestion : @"unduhan", 137);
    NSString *folder = NSSearchPathForDirectoriesInDomains(NSDownloadsDirectory, NSUserDomainMask, YES).firstObject;
    NSTextField *destination = entry(form, @"Folder", folder, 104);
    NSTextField *category = entry(form, @"Kategori", @"Umum", 71);
    NSTextField *tag = entry(form, @"Tag", @"", 38);
    NSPopUpButton *priority = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(90, 2, 180, 26)];
    [priority addItemsWithTitles:@[@"Normal", @"Tinggi", @"Rendah"]];
    priority.accessibilityLabel = @"Prioritas";
    [form addSubview:priority];
    NSTextField *label = [NSTextField labelWithString:@"Prioritas"];
    label.frame = NSMakeRect(0, 2, 85, 24);
    [form addSubview:label];
    panel.accessoryView = form;
    [panel addButtonWithTitle:@"Unduh"];
    [panel addButtonWithTitle:@"Lewati"];
    NSString *problem = public_url(line) ? @"" : @"URL tidak sah. Perbaiki sumber atau lewati baris ini.";
    while (true) {
        panel.informativeText = [NSString stringWithFormat:@"Publik · Ukuran belum diketahui · Sekarang · Tanpa transfer\n%@", problem];
        if ([panel runModal] != NSAlertFirstButtonReturn) return;
        NSURL *url = public_url(source.stringValue);
        if (!url) {
            problem = @"Gunakan URL HTTP atau HTTPS tanpa kredensial.";
            continue;
        }
        NSMutableDictionary *options = [@{@"url":url.absoluteString, @"folder":destination.stringValue,
            @"name":name.stringValue, @"category":category.stringValue, @"tag":tag.stringValue,
            @"priority":priority.titleOfSelectedItem} mutableCopy];
        if ([url.scheme isEqual:@"http"]) {
            NSAlert *alert = [NSAlert new];
            alert.messageText = @"HTTP tidak melindungi isi unduhan";
            alert.informativeText = @"Pihak lain dapat membaca atau mengubah berkas selama pengiriman.";
            [alert addButtonWithTitle:@"Kembali"];
            [alert addButtonWithTitle:@"Tetap unduh"];
            if ([alert runModal] != NSAlertSecondButtonReturn) continue;
            options[@"http"] = @YES;
        }
        while (true) {
            NSData *json = [NSJSONSerialization dataWithJSONObject:options options:0 error:nil];
            int result = send_public(json.bytes, json.length);
            if (!result) return;
            if (result != 13) {
                problem = result == 16 ? @"Nama terpakai atau dicadangkan. Pilih nama lain." :
                          result == 15 ? @"Pilih folder lokal pada volume kerja." :
                          result == 3 ? @"Periksa nama berkas dan panjang isian." :
                          @"Periksa status worker sebelum mencoba kembali.";
                break;
            }
            NSNumber *previous = @(bdsm_field(3));
            NSAlert *alert = [NSAlert new];
            alert.messageText = [NSString stringWithFormat:@"URL sudah ada di unduhan %@", previous];
            [alert addButtonWithTitle:@"Lewati"];
            [alert addButtonWithTitle:@"Buat salinan"];
            if ([alert runModal] != NSAlertSecondButtonReturn) return;
            options[@"duplicate"] = previous;
        }
    }
}

int32_t bdsm_panel(void) {
    @autoreleasepool {
        NSAlert *alert = [NSAlert new];
        alert.messageText = @"Unduhan baru";
        alert.informativeText = @"Tempel satu URL per baris. Tinjau lalu unduh atau lewati setiap berkas.";
        NSScrollView *scroll = [[NSScrollView alloc] initWithFrame:NSMakeRect(0, 0, 480, 140)];
        NSTextView *input = [[NSTextView alloc] initWithFrame:scroll.bounds];
        input.richText = NO;
        input.automaticQuoteSubstitutionEnabled = NO;
        input.accessibilityLabel = @"Daftar URL";
        scroll.documentView = input;
        scroll.hasVerticalScroller = YES;
        alert.accessoryView = scroll;
        [alert addButtonWithTitle:@"Tinjau"];
        [alert addButtonWithTitle:@"Batal"];
        alert.window.initialFirstResponder = input;
        if ([alert runModal] == NSAlertFirstButtonReturn) {
            for (NSString *row in [input.string componentsSeparatedByCharactersInSet:NSCharacterSet.newlineCharacterSet]) {
                NSString *line = [row stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
                if (line.length) review(line);
            }
        }
        return 0;
    }
}

extern int32_t bdsm_client(int32_t command, int64_t id);

static NSString *skipReason(int code) {
    switch (code) {
        case 5: return @"Sudah selesai, dibatalkan atau tidak tersedia";
        case 14: return @"Izin HTTP diperlukan";
        case 15: return @"Periksa folder, izin dan volume";
        case 16: return @"Nama masih terpakai, bagian tetap disimpan";
        case 17: return @"Status berubah, pilih lagi";
        case 18: return @"Tindakan tidak sesuai status";
        case 20: return @"Dibatalkan, pembersihan menunggu bukti file";
        case 19: return @"Periksa URL asli atau pilih Unduh ulang dengan nama baru";
        default: return @"Periksa worker dan penyimpanan";
    }
}

int32_t bdsm_controls(void) {
    @autoreleasepool {
        Number selected = bdsm_field(3), count = bdsm_field(7);
        NSAlert *panel = [NSAlert new];
        panel.messageText = @"Kelola unduhan";
        panel.informativeText = @"Pilih unduhan. Setelah restart, isi URL asli untuk lanjut atau coba lagi. URL tidak disimpan.";
        NSScrollView *scroll = [[NSScrollView alloc] initWithFrame:NSMakeRect(0, 48, 540, 200)];
        scroll.hasVerticalScroller = YES;
        NSView *rows = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 520, MAX(200, count * 36))];
        NSMutableArray *items = [NSMutableArray new];
        NSArray *states = @[@"Kosong", @"Antre", @"Aktif", @"Dijeda", @"Tertahan", @"Selesai"];
        Number previous = 0;
        for (Number i = 0; i < count; ++i) {
            int result = bdsm_client(previous ? NEXT_JOB : STATUS, previous ? previous : -1);
            if (result) return result;
            Number id = bdsm_field(3);
            if (id <= previous) break;
            previous = id;
            NSString *state = bdsm_field(10) == 7 ? @"Dibatalkan" : states[bdsm_field(9)];
            NSString *label = [NSString stringWithFormat:@"%lld · %@ · %lld byte", id, state, bdsm_field(5)];
            NSButton *check = [NSButton checkboxWithTitle:label target:nil action:nil];
            check.state = id == selected ? NSControlStateValueOn : NSControlStateValueOff;
            CGFloat y = rows.frame.size.height - (i + 1) * 36;
            check.frame = NSMakeRect(0, y, 260, 30);
            [rows addSubview:check];
            NSTextField *source = [NSTextField textFieldWithString:@""];
            source.placeholderString = @"URL asli";
            source.accessibilityLabel = [NSString stringWithFormat:@"URL unduhan %lld", id];
            source.frame = NSMakeRect(265, y, 250, 26);
            [rows addSubview:source];
            [items addObject:@[@(id), @(bdsm_field(4)), check, source]];
        }
        scroll.documentView = rows;
        [rows scrollPoint:NSMakePoint(0, rows.frame.size.height - 200)];
        NSView *form = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 540, 250)];
        [form addSubview:scroll];
        NSPopUpButton *choice = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(0, 5, 295, 32)];
        choice.accessibilityLabel = @"Tindakan";
        [choice addItemsWithTitles:@[@"Jeda", @"Lanjutkan", @"Coba lagi", @"Dahulukan", @"Turunkan prioritas",
                                     @"Batal dan simpan bagian", @"Batal dan bersihkan bagian"]];
        [form addSubview:choice];
        NSButton *http = [NSButton checkboxWithTitle:@"Izinkan HTTP tanpa enkripsi" target:nil action:nil];
        http.frame = NSMakeRect(300, 5, 240, 32);
        [form addSubview:http];
        panel.accessoryView = form;
        [panel addButtonWithTitle:@"Terapkan"];
        [panel addButtonWithTitle:@"Tutup"];
        if ([panel runModal] == NSAlertFirstButtonReturn) {
            NSArray *actions = @[@"pause", @"resume", @"retry", @"first", @"last", @"keep", @"discard"];
            NSString *action = actions[choice.indexOfSelectedItem];
            NSMutableArray *skips = [NSMutableArray new];
            int changed = 0;
            for (NSArray *item in items) {
                NSButton *check = item[2];
                if (check.state != NSControlStateValueOn) continue;
                NSTextField *source = item[3];
                NSDictionary *opts = @{@"action":action, @"version":item[1], @"allowProgress":@YES, @"url":source.stringValue,
                                       @"http":@(http.state == NSControlStateValueOn)};
                NSData *json = [NSJSONSerialization dataWithJSONObject:opts options:0 error:nil];
                int result = send_control([item[0] longLongValue], json.bytes, json.length);
                if (result) [skips addObject:[NSString stringWithFormat:@"%@ · %@", item[0], skipReason(result)]];
                else changed++;
            }
            NSAlert *summary = [NSAlert new];
            summary.messageText = [NSString stringWithFormat:@"%d diterapkan, %lu dilewati", changed, skips.count];
            summary.informativeText = [skips componentsJoinedByString:@"\n"];
            [summary runModal];
        }
        return bdsm_client(STATUS, selected);
    }
}

#include "site_panel.inc"
