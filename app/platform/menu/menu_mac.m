// The Mac's own menus, and what its title bars do. Blood knows of the other button, but its window on
// the Mac keeps every press of it to itself. So we hear of it before Blood does, and hand it on.
#import <AppKit/AppKit.h>
#include "menu.h"

extern void *blood_mac_nswindow(uint64_t host);
extern uint64_t blood_ui_post_event(uint64_t host, uint64_t kind, uint64_t mods, int64_t a,
                                    int64_t b);

// As Blood counts them, with places in sixteenths of a point.
enum { MOVE = 3, DOWN = 4, UP = 5, OTHER_BUTTON = 1 << 16 };
static NSInteger const LINES_COUNT_MAX = 64;

@interface AtriumMenu : NSObject
@property(nonatomic) NSInteger chosen;
@end
@implementation AtriumMenu
- (void)choose:(NSMenuItem *)item { self.chosen = item.tag; }
@end

static id<NSObject> monitor;
static uint64_t watched;
static NSMenu *next;
static AtriumMenu *listener;

// Mails are views of the web engine, which has a menu of its own.
static bool is_drawn_by_blood(NSView *hit) {
    return hit && [NSStringFromClass(hit.class) hasPrefix:@"Ui"];
}

// The title bar lies over our buttons, and the system cannot know what is between them. So Blood gets
// every second press there, and the system none: both of them would undo each other.
static NSEvent *hear_bar(NSEvent *event, double y, double bar_height, int64_t a, int64_t b) {
    static BOOL is_taken;
    if (event.type == NSEventTypeLeftMouseUp) {
        if (!is_taken) return event;
        is_taken = NO;
        blood_ui_post_event(watched, UP, 0, a, b);
        return nil;
    }
    is_taken = event.clickCount > 1 && y < bar_height
        && !(event.modifierFlags & NSEventModifierFlagControl);
    if (!is_taken) return event;
    blood_ui_post_event(watched, MOVE, 0, a, b);
    blood_ui_post_event(watched, DOWN, 0, a, b);
    return nil;
}

static NSEvent *hear(NSEvent *event) {
    NSWindow *window = (__bridge NSWindow *)blood_mac_nswindow(watched);
    NSView *content = window.contentView;
    if (!content || event.window != window) return event;
    NSPoint at = [content convertPoint:event.locationInWindow fromView:nil];
    NSPoint above = [content.superview convertPoint:at fromView:content];
    double y = content.isFlipped ? at.y : NSHeight(content.bounds) - at.y;
    int64_t a = llround(at.x * 16), b = llround(y * 16);
    if (event.type == NSEventTypeLeftMouseUp) return hear_bar(event, y, 0, a, b);
    if (!is_drawn_by_blood([content hitTest:above])) return event;
    if (event.type == NSEventTypeLeftMouseDown) {
        double bar_height = NSHeight(window.frame) - NSMaxY(window.contentLayoutRect);
        return hear_bar(event, y, bar_height, a, b);
    }
    blood_ui_post_event(watched, MOVE, 0, a, b);
    blood_ui_post_event(watched, DOWN, OTHER_BUTTON, a, b);
    // The menu takes the real one.
    blood_ui_post_event(watched, UP, OTHER_BUTTON, a, b);
    return nil;
}

uint32_t atrium_menu_watch(uint64_t host) {
    if (!NSThread.isMainThread || !blood_mac_nswindow(host)) return 0;
    watched = host;
    if (!monitor) {
        NSEventMask presses = NSEventMaskRightMouseDown | NSEventMaskLeftMouseDown
            | NSEventMaskLeftMouseUp;
        monitor = [NSEvent addLocalMonitorForEventsMatchingMask:presses handler:^(NSEvent *event) {
            return hear(event);
        }];
    }
    return monitor != nil;
}

void atrium_menu_fill(uint64_t host) {
    NSWindow *window = (__bridge NSWindow *)blood_mac_nswindow(host);
    if (!NSThread.isMainThread || !window) return;
    if (window.styleMask & NSWindowStyleMaskFullScreen) return;
    NSString *wish = [NSUserDefaults.standardUserDefaults
        stringForKey:@"AppleActionOnDoubleClick"];
    if ([wish isEqualToString:@"None"]) return;
    if ([wish isEqualToString:@"Minimize"]) [window miniaturize:nil];
    else [window zoom:nil];
}

static NSMenu *empty_menu(void) {
    NSMenu *menu = [NSMenu new];
    // Other programs may not add to it.
    menu.allowsContextMenuPlugIns = NO;
    return menu;
}

void atrium_menu_add(const uint8_t *title, size_t title_len, uint32_t flags) {
    NSString *text = [[NSString alloc] initWithBytes:title length:title_len
                                            encoding:NSUTF8StringEncoding];
    if (!next) next = empty_menu();
    if (!listener) listener = [AtriumMenu new];
    if (!text || next.numberOfItems >= LINES_COUNT_MAX) return;
    if (flags & ATRIUM_MENU_APART && next.numberOfItems > 0) {
        [next addItem:NSMenuItem.separatorItem];
    }
    NSMenuItem *item = [next addItemWithTitle:text action:@selector(choose:) keyEquivalent:@""];
    item.target = listener;
    item.state = flags & ATRIUM_MENU_ON ? NSControlStateValueOn : NSControlStateValueOff;
    NSInteger count = 0;
    for (NSMenuItem *known in next.itemArray) count += !known.isSeparatorItem;
    item.tag = count;
}

static void open_menu(NSMenu *menu, uint64_t host) {
    NSWindow *window = (__bridge NSWindow *)blood_mac_nswindow(host);
    if (!NSThread.isMainThread || !window || menu.numberOfItems == 0) return;
    menu.appearance = window.effectiveAppearance;
    [menu popUpMenuPositioningItem:nil atLocation:NSEvent.mouseLocation inView:nil];
    // With the control key it was the first button, and the menu took the end of that click.
    blood_ui_post_event(host, UP, 0, 0, 0);
}

uint32_t atrium_menu_show(uint64_t host) {
    @autoreleasepool {
        NSMenu *menu = next;
        next = nil;
        listener.chosen = 0;
        open_menu(menu, host);
        return (uint32_t)listener.chosen;
    }
}

void atrium_menu_edit(uint64_t host) {
    @autoreleasepool {
        // The field is drawn by Blood, which does these itself. A mail may still have the keyboard.
        NSWindow *window = (__bridge NSWindow *)blood_mac_nswindow(host);
        for (NSView *view in window.contentView.subviews) {
            if ([NSStringFromClass(view.class) isEqualToString:@"UiMetalView"]) {
                [window makeFirstResponder:view];
            }
        }
        NSMenu *menu = empty_menu();
        [menu addItemWithTitle:@"Cut" action:@selector(cut:) keyEquivalent:@""];
        [menu addItemWithTitle:@"Copy" action:@selector(copy:) keyEquivalent:@""];
        [menu addItemWithTitle:@"Paste" action:@selector(paste:) keyEquivalent:@""];
        [menu addItem:NSMenuItem.separatorItem];
        [menu addItemWithTitle:@"Select All" action:@selector(selectAll:) keyEquivalent:@""];
        open_menu(menu, host);
    }
}
