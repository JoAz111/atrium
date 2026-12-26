// A Mac app stays in the Dock when its window closes. Blood reports the red button and Quit as the
// same event, so the app cannot tell them apart. Here the button never gets that far: it hides the
// app, and the system shows it again by itself, from the Dock or from what it said about new mail.
#import <AppKit/AppKit.h>
#include "stay.h"

extern void *blood_mac_nswindow(uint64_t host);

@interface AtriumStay : NSObject
@property(nonatomic, weak) NSWindow *window;
@property(nonatomic) id<NSObject> activity;
@end

@implementation AtriumStay
- (void)close:(id)sender {
    // The system would keep the empty space of a hidden app.
    if (self.window.styleMask & NSWindowStyleMaskFullScreen) {
        [self.window toggleFullScreen:sender];
        return;
    }
    [NSApp hide:sender];
}
@end

static AtriumStay *stay;

uint32_t atrium_stay_keep(uint64_t host) {
    if (!NSThread.isMainThread) return 0;
    @autoreleasepool {
        NSWindow *window = (__bridge NSWindow *)blood_mac_nswindow(host);
        NSButton *button = [window standardWindowButton:NSWindowCloseButton];
        if (!button) return 0;
        if (button.target && button.target == stay) return 1;
        if (!stay) {
            stay = [AtriumStay new];
            // Otherwise the system slows a hidden app down, and mail would come late. The computer
            // may still sleep.
            stay.activity = [NSProcessInfo.processInfo
                beginActivityWithOptions:NSActivityUserInitiatedAllowingIdleSystemSleep
                                  reason:@"Looks for new mail"];
        }
        stay.window = window;
        // The system sends the key and the menu through this button as well.
        button.target = stay;
        button.action = @selector(close:);
        return 1;
    }
}

uint32_t atrium_stay_is_hidden(void) { return NSApp.isHidden ? 1 : 0; }
