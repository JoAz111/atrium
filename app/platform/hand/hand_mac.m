// For the scenarios: a hand on a window that nobody sees. Its events go through the queue of the
// system, so Blood and the web engine get them exactly as they get those of a person.
#import <AppKit/AppKit.h>
#import <WebKit/WebKit.h>
#import <objc/runtime.h>
#include "hand.h"

extern void *blood_mac_nswindow(uint64_t host);
// Not documented. Without it a wheel cannot be aimed at a window that is away from the screens.
extern void CGEventSetWindowLocation(CGEventRef event, CGPoint location);
static CGEventField const WINDOW_NUMBER = 51;

// Not documented either. Web engines work in a process of their own, and this is how WebKit's own
// tests hear that it is done.
@interface WKWebView (AtriumHand)
- (void)_doAfterProcessingAllPendingMouseEvents:(dispatch_block_t)action;
- (void)_doAfterNextPresentationUpdate:(dispatch_block_t)action;
@end

// Further away than any screen is.
static CGFloat const AWAY = -30000;
static NSWindow *held;
static uint32_t asked_count, answered_count;
static NSPasteboard *board;

static NSWindow *key_window(id self, SEL name) { (void)self; (void)name; return held; }
static BOOL is_key(id self, SEL name) { (void)name; return self == held; }
static BOOL takes_press(id self, SEL name, NSEvent *event) {
    (void)self; (void)name; (void)event;
    return YES;
}
static NSPasteboard *any_board(id self, SEL name) { (void)self; (void)name; return board; }
static NSPasteboard *named_board(id self, SEL name, NSString *which) {
    (void)self; (void)name; (void)which;
    return board;
}

static void (*send_before)(id, SEL, NSEvent *);
// The system hands typed keys only to a window that really has the keyboard, so this does it.
static void pass_on(id self, SEL name, NSEvent *event) {
    bool is_typed = event.type == NSEventTypeKeyDown && event.window == held;
    bool is_command = event.modifierFlags & NSEventModifierFlagCommand;
    if (is_typed && !is_command) [held sendEvent:event];
    else send_before(self, name, event);
}

static void replace(Class owner, SEL name, IMP with) {
    method_setImplementation(class_getInstanceMethod(owner, name), with);
}

uint32_t atrium_hand_hold(uint64_t host) {
    if (!NSThread.isMainThread) return 0;
    held = (__bridge NSWindow *)blood_mac_nswindow(host);
    if (!held) return 0;
    if (!board) {
        // The clipboard of whoever runs this stays theirs.
        board = [NSPasteboard pasteboardWithUniqueName];
        Class boards = object_getClass(NSPasteboard.class);
        replace(boards, @selector(generalPasteboard), (IMP)any_board);
        replace(boards, @selector(pasteboardWithName:), (IMP)named_board);
        // The keyboard stays theirs as well: the window only believes that it has it.
        replace(NSApplication.class, @selector(keyWindow), (IMP)key_window);
        Method sends = class_getInstanceMethod(NSApplication.class, @selector(sendEvent:));
        send_before = (void (*)(id, SEL, NSEvent *))method_getImplementation(sends);
        method_setImplementation(sends, (IMP)pass_on);
        replace(NSWindow.class, @selector(isKeyWindow), (IMP)is_key);
        // The first press on an app in the background would only bring it forward.
        replace(WKWebView.class, @selector(acceptsFirstMouse:), (IMP)takes_press);
    }
    // The web engine does nothing for a window that is not open, so it is: far from every screen,
    // and without any color.
    held.alphaValue = 0;
    held.ignoresMouseEvents = YES;
    held.collectionBehavior = NSWindowCollectionBehaviorTransient;
    [held orderBack:nil];
    // Opening it would bring it back to a screen, so this comes after.
    [held setFrameOrigin:NSMakePoint(AWAY, AWAY)];
    return 1;
}

static NSPoint point_of(float x, float y) {
    return NSMakePoint(x, NSHeight(held.contentView.bounds) - y);
}

void atrium_hand_mouse(uint32_t kind, float x, float y) {
    NSEventType const types[] = {
        NSEventTypeMouseMoved, NSEventTypeLeftMouseDown, NSEventTypeLeftMouseDragged,
        NSEventTypeLeftMouseUp,
    };
    if (!held || kind >= sizeof types / sizeof *types) return;
    [NSApp postEvent:[NSEvent mouseEventWithType:types[kind] location:point_of(x, y)
                                   modifierFlags:0
                                       timestamp:NSProcessInfo.processInfo.systemUptime
                                    windowNumber:held.windowNumber context:nil eventNumber:0
                                      clickCount:kind == 0 ? 0 : 1 pressure:kind == 3 ? 0 : 1]
             atStart:NO];
}

void atrium_hand_wheel(float x, float y, int32_t by, uint32_t phase) {
    if (!held) return;
    CGEventRef turn = CGEventCreateScrollWheelEvent2(NULL, kCGScrollEventUnitPixel, 1, by, 0, 0);
    if (!turn) return;
    CGEventSetIntegerValueField(turn, WINDOW_NUMBER, held.windowNumber);
    CGEventSetIntegerValueField(turn, kCGScrollWheelEventScrollPhase, phase);
    CGFloat height = NSHeight(held.frame);
    CGEventSetWindowLocation(turn, CGPointMake(x, height - point_of(x, y).y));
    [NSApp postEvent:[NSEvent eventWithCGEvent:turn] atStart:NO];
    CFRelease(turn);
}

void atrium_hand_key(uint32_t letter, uint32_t is_command) {
    if (!held || letter == 0 || letter > 127) return;
    NSString *text = [NSString stringWithFormat:@"%c", (char)letter];
    [NSApp postEvent:[NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint
                                 modifierFlags:is_command ? NSEventModifierFlagCommand : 0
                                     timestamp:NSProcessInfo.processInfo.systemUptime
                                  windowNumber:held.windowNumber context:nil characters:text
                   charactersIgnoringModifiers:text isARepeat:NO keyCode:0]
             atStart:NO];
}

size_t atrium_hand_copied(uint8_t *text, size_t text_len) {
    NSString *copied = [board stringForType:NSPasteboardTypeString];
    NSData *bytes = [copied dataUsingEncoding:NSUTF8StringEncoding];
    if (!bytes || bytes.length > text_len) return 0;
    memcpy(text, bytes.bytes, bytes.length);
    [board clearContents];
    return bytes.length;
}

void atrium_hand_ask(void) {
    NSMutableArray<NSView *> *open = [NSMutableArray arrayWithObject:held.contentView];
    // Ends: views have no loops, and each is taken out once.
    while (open.count > 0) {
        NSView *view = open.lastObject;
        [open removeLastObject];
        [open addObjectsFromArray:view.subviews];
        if (![view isKindOfClass:WKWebView.class] || view.isHiddenOrHasHiddenAncestor) continue;
        WKWebView *web = (WKWebView *)view;
        asked_count += 1;
        [web _doAfterProcessingAllPendingMouseEvents:^{
            [web _doAfterNextPresentationUpdate:^{ answered_count += 1; }];
        }];
    }
}

uint32_t atrium_hand_waits(void) { return asked_count - answered_count; }
