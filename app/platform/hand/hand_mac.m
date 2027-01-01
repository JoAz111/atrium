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
// The system hands keys only to a window that really has the keyboard, so this does it, in the same
// order: with the command key, the window comes first, and then the menu.
static void pass_on(id self, SEL name, NSEvent *event) {
    bool is_typed = event.type == NSEventTypeKeyDown && event.window == held;
    bool is_command = event.modifierFlags & NSEventModifierFlagCommand;
    if (!is_typed) { send_before(self, name, event); return; }
    if (is_command && [held performKeyEquivalent:event]) return;
    if (is_command && [NSApp.mainMenu performKeyEquivalent:event]) return;
    [held sendEvent:event];
}

static NSString *wanted;
static NSMutableString *offered;
// What the system does with a menu, without the menu.
static void go_through(NSMenu *menu) {
    if (menu.numberOfItems == 0) return;
    [menu update];
    if (!offered) offered = [NSMutableString new];
    NSMenuItem *taken = nil;
    bool is_apart = false;
    for (NSMenuItem *item in menu.itemArray) {
        if (item.isSeparatorItem) is_apart = true;
        if (item.isSeparatorItem || item.isHidden) continue;
        if (offered.length > 0) [offered appendString:is_apart ? @" || " : @" | "];
        is_apart = false;
        [offered appendString:item.title];
        if (item.state == NSControlStateValueOn) [offered appendString:@"*"];
        if (!item.isEnabled) [offered appendString:@" (off)"];
        if (item.isEnabled && [item.title isEqualToString:wanted]) taken = item;
    }
    wanted = nil;
    if (taken) [NSApp sendAction:taken.action to:taken.target from:taken];
}
static BOOL pop_up(id self, SEL name, NSMenuItem *item, NSPoint at, NSView *view) {
    (void)name; (void)item; (void)at; (void)view;
    go_through(self);
    return YES;
}
static void pop_up_for(id self, SEL name, NSMenu *menu, NSEvent *event, NSView *view) {
    (void)self; (void)name;
    [view willOpenMenu:menu withEvent:event];
    go_through(menu);
}

static void replace(Class owner, SEL name, IMP with) {
    method_setImplementation(class_getInstanceMethod(owner, name), with);
}

static NSRect any_place(id self, SEL name, NSRect frame, NSScreen *screen) {
    (void)self; (void)name; (void)screen;
    return frame;
}

static uint32_t fills;
// It would come back to a screen.
static void fill(id self, SEL name, id sender) {
    (void)self; (void)name; (void)sender;
    fills += 1;
}

uint32_t atrium_hand_hold(uint64_t host, float w, float h) {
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
        // The system would make it fit the screen, and then less is on it than a scenario expects.
        replace(NSWindow.class, @selector(zoom:), (IMP)fill);
        replace(NSWindow.class, @selector(constrainFrameRect:toScreen:), (IMP)any_place);
        replace(NSMenu.class, @selector(popUpMenuPositioningItem:atLocation:inView:), (IMP)pop_up);
        replace(object_getClass(NSMenu.class), @selector(popUpContextMenu:withEvent:forView:),
                (IMP)pop_up_for);
        // The first press on an app in the background would only bring it forward.
        replace(WKWebView.class, @selector(acceptsFirstMouse:), (IMP)takes_press);
    }
    // The web engine does nothing for a window that is not open, so it is: far from every screen,
    // and without any color.
    held.alphaValue = 0;
    held.ignoresMouseEvents = YES;
    held.collectionBehavior = NSWindowCollectionBehaviorTransient;
    [held orderBack:nil];
    [held setContentSize:NSMakeSize(w, h)];
    // Opening it would bring it back to a screen, so this comes after.
    [held setFrameOrigin:NSMakePoint(AWAY, AWAY)];
    return 1;
}

static NSPoint point_of(float x, float y) {
    return NSMakePoint(x, NSHeight(held.contentView.bounds) - y);
}

static void post(NSEventType type, float x, float y, NSInteger count) {
    [NSApp postEvent:[NSEvent mouseEventWithType:type location:point_of(x, y) modifierFlags:0
                                       timestamp:NSProcessInfo.processInfo.systemUptime
                                    windowNumber:held.windowNumber context:nil eventNumber:0
                                      clickCount:count
                                        pressure:type == NSEventTypeLeftMouseUp ? 0 : 1]
             atStart:NO];
}

void atrium_hand_mouse(uint32_t kind, float x, float y) {
    NSEventType const types[] = {
        NSEventTypeMouseMoved, NSEventTypeLeftMouseDown, NSEventTypeLeftMouseDragged,
        NSEventTypeLeftMouseUp, NSEventTypeRightMouseDown,
    };
    if (held && kind < sizeof types / sizeof *types) post(types[kind], x, y, kind == 0 ? 0 : 1);
}

void atrium_hand_twice(float x, float y) {
    // Ends: it counts up to 2.
    for (NSInteger count = 1; held && count <= 2; count++) {
        post(NSEventTypeLeftMouseDown, x, y, count);
        post(NSEventTypeLeftMouseUp, x, y, count);
    }
}

uint32_t atrium_hand_fills(void) {
    uint32_t count = fills;
    fills = 0;
    return count;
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

// Web engines know these keys by their numbers and not by what they send.
static unsigned short code_of(uint32_t letter) {
    switch (letter) {
        case '\r': return 36;
        case '\t': return 48;
        case 27: return 53;
        default: return 0;
    }
}

void atrium_hand_key(uint32_t letter, uint32_t mods) {
    if (!held || letter == 0 || letter > 127 || mods > 3) return;
    NSEventModifierFlags flags = (mods & 1 ? NSEventModifierFlagCommand : 0)
        | (mods & 2 ? NSEventModifierFlagShift : 0);
    // With shift, Tab sends another character.
    char sent = letter == '\t' && mods & 2 ? NSBackTabCharacter : (char)letter;
    NSString *text = [NSString stringWithFormat:@"%c", sent];
    [NSApp postEvent:[NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint
                                 modifierFlags:flags
                                     timestamp:NSProcessInfo.processInfo.systemUptime
                                  windowNumber:held.windowNumber context:nil characters:text
                   charactersIgnoringModifiers:text isARepeat:NO keyCode:code_of(letter)]
             atStart:NO];
}

void atrium_hand_choose(const uint8_t *title, size_t title_len) {
    wanted = [[NSString alloc] initWithBytes:title length:title_len encoding:NSUTF8StringEncoding];
}

size_t atrium_hand_menu(uint8_t *text, size_t text_len) {
    NSData *bytes = [offered dataUsingEncoding:NSUTF8StringEncoding];
    offered = nil;
    if (!bytes || bytes.length > text_len) return 0;
    memcpy(text, bytes.bytes, bytes.length);
    return bytes.length;
}

size_t atrium_hand_copied(uint8_t *text, size_t text_len) {
    NSString *copied = [board stringForType:NSPasteboardTypeString];
    NSData *bytes = [copied dataUsingEncoding:NSUTF8StringEncoding];
    if (!bytes || bytes.length > text_len) return 0;
    memcpy(text, bytes.bytes, bytes.length);
    [board clearContents];
    return bytes.length;
}

// Every web view that can be seen, the ones below others first.
static NSArray<WKWebView *> *web_views(void) {
    NSMutableArray<NSView *> *open = [NSMutableArray arrayWithObject:held.contentView];
    NSMutableArray<WKWebView *> *found = [NSMutableArray new];
    // Ends: views have no loops, and each is taken out once.
    while (open.count > 0) {
        NSView *view = open.firstObject;
        [open removeObjectAtIndex:0];
        if (view.isHiddenOrHasHiddenAncestor) continue;
        if ([view isKindOfClass:WKWebView.class]) [found addObject:(WKWebView *)view];
        else if (view != held.contentView) [open addObjectsFromArray:view.subviews];
        else {
            // Mails that wait to be opened lie behind the drawing of the window.
            bool is_behind = true;
            for (NSView *sub in view.subviews) {
                if (![NSStringFromClass(sub.class) isEqualToString:@"AtriumFrame"]) is_behind = false;
                if (!is_behind) [open addObject:sub];
            }
        }
    }
    return found;
}

void atrium_hand_ask(void) {
    for (WKWebView *web in web_views()) {
        asked_count += 1;
        [web _doAfterProcessingAllPendingMouseEvents:^{
            [web _doAfterNextPresentationUpdate:^{ answered_count += 1; }];
        }];
    }
}

static void draw_into(NSBitmapImageRep *page, NSImage *image, WKWebView *web) {
    CGFloat scale = page.pixelsWide / NSWidth(held.contentView.bounds);
    NSRect all = [web convertRect:web.bounds toView:nil];
    NSRect seen = [web.superview convertRect:web.superview.bounds toView:nil];
    [NSGraphicsContext saveGraphicsState];
    NSGraphicsContext.currentContext = [NSGraphicsContext graphicsContextWithBitmapImageRep:page];
    CGContextScaleCTM(NSGraphicsContext.currentContext.CGContext, scale, scale);
    NSRectClip(seen);
    [image drawInRect:all];
    [NSGraphicsContext restoreGraphicsState];
}

// Not every kind of picture can be drawn on, so this makes one that can. A point is a dot in it.
static NSBitmapImageRep *canvas_from(NSImageRep *before) {
    NSBitmapImageRep *page = [[NSBitmapImageRep alloc]
        initWithBitmapDataPlanes:NULL pixelsWide:before.pixelsWide pixelsHigh:before.pixelsHigh
                   bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO
                  colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:0 bitsPerPixel:0];
    if (!page) return nil;
    [NSGraphicsContext saveGraphicsState];
    NSGraphicsContext.currentContext = [NSGraphicsContext graphicsContextWithBitmapImageRep:page];
    [before drawInRect:NSMakeRect(0, 0, page.pixelsWide, page.pixelsHigh)];
    [NSGraphicsContext restoreGraphicsState];
    return page;
}

void atrium_hand_draw(const uint8_t *path, size_t path_len) {
    NSString *to = [[NSString alloc] initWithBytes:path length:path_len
                                          encoding:NSUTF8StringEncoding];
    NSImageRep *before = [NSBitmapImageRep imageRepWithData:[NSData dataWithContentsOfFile:to]];
    NSArray<WKWebView *> *views = web_views();
    if (!before || views.count == 0) return;
    NSBitmapImageRep *page = canvas_from(before);
    if (!page) return;
    NSMutableDictionary<NSNumber *, NSImage *> *images = [NSMutableDictionary new];
    __block NSUInteger left_count = views.count;
    asked_count += 1;
    for (NSUInteger i = 0; i < views.count; i++) {
        // A cursor blinks, and no two pictures would be the same.
        [views[i] evaluateJavaScript:@"document.documentElement.style.caretColor = 'transparent'"
                             inFrame:nil inContentWorld:WKContentWorld.defaultClientWorld
                   completionHandler:nil];
        [views[i] takeSnapshotWithConfiguration:nil
                              completionHandler:^(NSImage *image, NSError *error) {
            (void)error;
            if (image) images[@(i)] = image;
            left_count -= 1;
            if (left_count > 0) return;
            for (NSUInteger k = 0; k < views.count; k++) {
                if (images[@(k)]) draw_into(page, images[@(k)], views[k]);
            }
            [[page representationUsingType:NSBitmapImageFileTypePNG properties:@{}]
                writeToFile:to atomically:YES];
            answered_count += 1;
        }];
    }
}

uint32_t atrium_hand_waits(void) { return asked_count - answered_count; }
