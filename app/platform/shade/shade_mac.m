// The app as a whole always looks like the system, since only its windows are given a look of their
// own. So its appearance says what the system has now, also when that changes with the sun.
#import <AppKit/AppKit.h>
#include "shade.h"

static NSString *const LOOK = @"effectiveAppearance";

static uint32_t is_dark;

static void look(void) {
    NSAppearanceName name = [NSApp.effectiveAppearance
        bestMatchFromAppearancesWithNames:@[NSAppearanceNameAqua, NSAppearanceNameDarkAqua]];
    is_dark = [name isEqualToString:NSAppearanceNameDarkAqua] ? 1 : 0;
}

@interface AtriumShade : NSObject
@end

@implementation AtriumShade
- (void)observeValueForKeyPath:(NSString *)path ofObject:(id)object
                        change:(NSDictionary *)change context:(void *)context {
    (void)path; (void)object; (void)change; (void)context;
    uint32_t before = is_dark;
    look();
    if (is_dark == before) return;
    // Ends the waiting of Blood, so that it draws again.
    [NSApp postEvent:[NSEvent otherEventWithType:NSEventTypeApplicationDefined location:NSZeroPoint
                                   modifierFlags:0 timestamp:0 windowNumber:0 context:nil
                                         subtype:0 data1:0 data2:0] atStart:NO];
}
@end

uint32_t atrium_shade_now(void) {
    static AtriumShade *shade;
    if (!NSThread.isMainThread) return 2;
    if (shade) return is_dark;
    @autoreleasepool {
        shade = [AtriumShade new];
        [NSApplication sharedApplication];
        [NSApp addObserver:shade forKeyPath:LOOK options:0 context:NULL];
        look();
    }
    return is_dark;
}
