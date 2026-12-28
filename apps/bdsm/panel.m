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
