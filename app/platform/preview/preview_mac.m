// Quick Look, the Mac's own look at files. Its panel asks the view that has the keyboard, and those
// around it, what to show. So a view without a size takes the keyboard for as long as it is open.
#import <AppKit/AppKit.h>
#import <CoreServices/CoreServices.h>
#import <QuickLookUI/QuickLookUI.h>
#include "preview.h"

extern void *blood_mac_nswindow(uint64_t host);

@interface AtriumPreview : NSView <QLPreviewPanelDataSource>
@property(nonatomic) NSURL *file;
@property(nonatomic, weak) NSResponder *before;
@end

@implementation AtriumPreview
- (BOOL)acceptsFirstResponder { return YES; }
- (BOOL)acceptsPreviewPanelControl:(QLPreviewPanel *)panel {
    (void)panel;
    return self.file != nil;
}
- (void)beginPreviewPanelControl:(QLPreviewPanel *)panel {
    panel.dataSource = self;
    [panel reloadData];
}
- (void)endPreviewPanelControl:(QLPreviewPanel *)panel {
    if (panel.dataSource == self) panel.dataSource = nil;
    self.file = nil;
    NSWindow *window = self.window;
    if (window.firstResponder == self) [window makeFirstResponder:self.before];
    self.before = nil;
}
- (NSInteger)numberOfPreviewItemsInPreviewPanel:(QLPreviewPanel *)panel {
    (void)panel;
    return self.file ? 1 : 0;
}
- (id<QLPreviewItem>)previewPanel:(QLPreviewPanel *)panel previewItemAtIndex:(NSInteger)index {
    (void)panel;
    return index == 0 ? self.file : nil;
}
@end

static NSURL *file_of(const uint8_t *path, size_t path_len) {
    NSString *text = [[NSString alloc] initWithBytes:path length:path_len
                                            encoding:NSUTF8StringEncoding];
    return text.length > 0 ? [NSURL fileURLWithPath:text isDirectory:NO] : nil;
}

uint32_t atrium_preview_show(uint64_t host, const uint8_t *path, size_t path_len) {
    static AtriumPreview *view;
    if (!NSThread.isMainThread) return 0;
    @autoreleasepool {
        NSWindow *window = (__bridge NSWindow *)blood_mac_nswindow(host);
        NSURL *file = file_of(path, path_len);
        if (!window || !file || ![file checkResourceIsReachableAndReturnError:nil]) return 0;
        if (!view) view = [[AtriumPreview alloc] initWithFrame:NSZeroRect];
        if (view.window != window) [window.contentView addSubview:view];
        view.file = file;
        if (window.firstResponder != view) {
            view.before = window.firstResponder;
            if (![window makeFirstResponder:view]) return 0;
        }
        QLPreviewPanel *panel = [QLPreviewPanel sharedPreviewPanel];
        [panel makeKeyAndOrderFront:nil];
        // It only looks for someone who has a file once it is there.
        [panel updateController];
        [panel reloadData];
        return 1;
    }
}

uint32_t atrium_preview_mark(const uint8_t *path, size_t path_len) {
    @autoreleasepool {
        NSURL *file = file_of(path, path_len);
        NSDictionary *origin = @{
            (__bridge NSString *)kLSQuarantineTypeKey:
                (__bridge NSString *)kLSQuarantineTypeEmailAttachment,
            (__bridge NSString *)kLSQuarantineAgentNameKey: @"Atrium",
        };
        return [file setResourceValue:origin forKey:NSURLQuarantinePropertiesKey error:nil] ? 1 : 0;
    }
}
