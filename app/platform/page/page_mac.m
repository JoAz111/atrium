// The Mac's own web engine, holding one mail. The mail cannot run scripts or go anywhere: scripts
// are off, and only our own load is let through. What it may fetch is up to `document`.
#import <AppKit/AppKit.h>
#import <WebKit/WebKit.h>
#include "page.h"

// Blood finds its own window this way as well. The function is part of its `ui` package.
extern void *blood_mac_nswindow(uint64_t host);

static NSUInteger const PAGES_COUNT_MAX = 200;
static NSUInteger const LINKS_COUNT_MAX = 16;
static double const HEIGHT_MAX = 200000;
// A mail that keeps its own ground is a card on ours.
static CGFloat const CORNER = 10;
static NSString *const HEIGHT_NAME = @"height";
static NSString *const TELL =
    @"const atriumTell = height => webkit.messageHandlers.height.postMessage(height);";

static NSString *text_of(const uint8_t *bytes, size_t len) {
    return [[NSString alloc] initWithBytes:bytes length:len encoding:NSUTF8StringEncoding];
}

static NSMutableDictionary<NSNumber *, id> *pages;
static NSMutableArray<NSString *> *links;

// Ends the waiting of Blood, so that it draws again.
static void wake(void) {
    [NSApp postEvent:[NSEvent otherEventWithType:NSEventTypeApplicationDefined location:NSZeroPoint
                                   modifierFlags:0 timestamp:0 windowNumber:0 context:nil
                                         subtype:0 data1:0 data2:0] atStart:NO];
}

// Cuts off what is scrolled out of sight. It steps aside for the wheel, so that Blood scrolls the
// whole conversation, and the mail in it.
@interface AtriumFrame : NSView
@end
@implementation AtriumFrame
- (BOOL)isFlipped { return YES; }
- (NSView *)hitTest:(NSPoint)point {
    return NSApp.currentEvent.type == NSEventTypeScrollWheel ? nil : [super hitTest:point];
}
@end

// Text can be selected and copied. All other keys belong to the window.
@interface AtriumWebView : WKWebView
@end
@implementation AtriumWebView
- (void)keyDown:(NSEvent *)event {
    if (event.modifierFlags & NSEventModifierFlagCommand) { [super keyDown:event]; return; }
    NSView *below = self.window.contentView.subviews.firstObject;
    if (below && [self.window makeFirstResponder:below]) [NSApp postEvent:event atStart:YES];
}
@end

@interface AtriumPage : NSObject <WKNavigationDelegate, WKScriptMessageHandler>
@property(nonatomic) AtriumWebView *view;
@property(nonatomic) AtriumFrame *frame;
@property(nonatomic) bool is_started, is_loaded;
@property(nonatomic) double height;
@end

@implementation AtriumPage
- (instancetype)initWithWidth:(CGFloat)width script:(NSString *)script isDark:(bool)is_dark {
    if (!(self = [super init])) return nil;
    WKWebViewConfiguration *c = [WKWebViewConfiguration new];
    c.websiteDataStore = WKWebsiteDataStore.nonPersistentDataStore;
    c.defaultWebpagePreferences.allowsContentJavaScript = NO;
    WKContentWorld *ours = WKContentWorld.defaultClientWorld;
    [c.userContentController addScriptMessageHandler:self contentWorld:ours name:HEIGHT_NAME];
    [c.userContentController addUserScript:
        [[WKUserScript alloc] initWithSource:[TELL stringByAppendingString:script]
                               injectionTime:WKUserScriptInjectionTimeAtDocumentEnd
                            forMainFrameOnly:YES inContentWorld:ours]];
    _view = [[AtriumWebView alloc] initWithFrame:NSMakeRect(0, 0, width, 600) configuration:c];
    _view.navigationDelegate = self;
    // Some mails bring their own dark design, and ask the system which one to use.
    _view.appearance = [NSAppearance appearanceNamed:
        is_dark ? NSAppearanceNameDarkAqua : NSAppearanceNameAqua];
    _view.underPageBackgroundColor = NSColor.clearColor;
    _view.wantsLayer = YES;
    _view.layer.cornerRadius = CORNER;
    _view.layer.masksToBounds = YES;
    return self;
}
- (void)close {
    // The web view holds on to whoever hears its messages, so this has to let go of it.
    [self.view.configuration.userContentController removeAllScriptMessageHandlers];
    self.view.navigationDelegate = nil;
    [self.view stopLoading];
    [self.frame removeFromSuperview];
}
- (void)userContentController:(WKUserContentController *)controller
      didReceiveScriptMessage:(WKScriptMessage *)message {
    (void)controller;
    if (![message.body isKindOfClass:NSNumber.class]) return;
    double height = [message.body doubleValue];
    if (!(height > 0) || height == self.height) return;
    self.height = MIN(height, HEIGHT_MAX);
    wake();
}
- (void)webView:(WKWebView *)view
    decidePolicyForNavigationAction:(WKNavigationAction *)action
                    decisionHandler:(void (^)(WKNavigationActionPolicy))decide {
    (void)view;
    decide(self.is_started ? WKNavigationActionPolicyCancel : WKNavigationActionPolicyAllow);
    self.is_started = true;
    NSString *address = action.request.URL.absoluteString;
    bool is_click = action.navigationType == WKNavigationTypeLinkActivated;
    if (is_click && address && links.count < LINKS_COUNT_MAX) {
        [links addObject:address];
        wake();
    }
}
- (void)webView:(WKWebView *)view didFinishNavigation:(WKNavigation *)navigation {
    (void)view; (void)navigation;
    self.is_loaded = true;
}
@end

// Lets the system work until `is_done`, or until the time is over. Returns whether it was done.
static bool wait_for(bool (^is_done)(void), NSDate *end) {
    while (!is_done() && end.timeIntervalSinceNow > 0) {
        [NSRunLoop.mainRunLoop runMode:NSDefaultRunLoopMode
                            beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];
    }
    return is_done();
}

uint32_t atrium_page_picture(const uint8_t *html, size_t html_len, const uint8_t *script,
                             size_t script_len, uint32_t is_dark, uint32_t width,
                             uint32_t wait_ms_max, const uint8_t *path, size_t path_len) {
    if (!NSThread.isMainThread) return 0;
    @autoreleasepool {
        [NSApplication sharedApplication];
        NSString *mail = text_of(html, html_len);
        NSString *ours = text_of(script, script_len);
        NSString *to = text_of(path, path_len);
        if (!mail || !ours || !to) return 0;
        NSDate *end = [NSDate dateWithTimeIntervalSinceNow:wait_ms_max / 1000.0];
        AtriumPage *page = [[AtriumPage alloc] initWithWidth:width script:ours
                                                     isDark:is_dark != 0];
        [page.view loadHTMLString:mail baseURL:nil];
        if (!wait_for(^{ return page.is_loaded; }, end)) return 0;

        if (!wait_for(^{ return (bool)(page.height > 0); }, end)) return 0;
        double height = page.height;
        [page.view setFrameSize:NSMakeSize(width, height)];

        __block bool is_drawn = false;
        __block NSImage *picture = nil;
        [page.view takeSnapshotWithConfiguration:nil
                               completionHandler:^(NSImage *image, NSError *error) {
            (void)error;
            picture = image;
            is_drawn = true;
        }];
        if (!wait_for(^{ return is_drawn; }, end) || !picture) return 0;
        NSBitmapImageRep *bits = [NSBitmapImageRep imageRepWithData:picture.TIFFRepresentation];
        NSData *png = [bits representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
        return [png writeToFile:to atomically:YES] ? (uint32_t)height : 0;
    }
}

void atrium_page_warm(void) {
    static AtriumPage *spare;
    if (spare || !NSThread.isMainThread) return;
    @autoreleasepool {
        spare = [[AtriumPage alloc] initWithWidth:600 script:@"" isDark:false];
        [spare.view loadHTMLString:@"" baseURL:nil];
    }
}

uint32_t atrium_page_open(uint64_t host, uint64_t key, const uint8_t *html, size_t html_len,
                          const uint8_t *script, size_t script_len, uint32_t is_dark) {
    if (!NSThread.isMainThread) return 0;
    @autoreleasepool {
        NSWindow *window = (__bridge NSWindow *)blood_mac_nswindow(host);
        NSString *mail = text_of(html, html_len);
        NSString *ours = text_of(script, script_len);
        if (!window || !mail || !ours || pages.count >= PAGES_COUNT_MAX) return 0;
        if (!pages) pages = [NSMutableDictionary new];
        if (!links) links = [NSMutableArray new];
        if (pages[@(key)]) return 1;
        AtriumPage *page = [[AtriumPage alloc] initWithWidth:600 script:ours isDark:is_dark != 0];
        page.frame = [[AtriumFrame alloc] initWithFrame:NSZeroRect];
        page.frame.clipsToBounds = YES;
        page.frame.hidden = YES;
        [page.frame addSubview:page.view];
        [window.contentView addSubview:page.frame];
        pages[@(key)] = page;
        [page.view loadHTMLString:mail baseURL:nil];
        return 1;
    }
}

void atrium_page_place(uint64_t key, const float *place, size_t place_len) {
    AtriumPage *page = pages[@(key)];
    if (!page || place_len != 8) return;
    NSRect all = NSMakeRect(place[0], place[1], place[2], place[3]);
    NSRect seen = NSIntersectionRect(all, NSMakeRect(place[4], place[5], place[6], place[7]));
    NSView *parent = page.frame.superview;
    // Out of sight it keeps its width, as its height depends on that.
    [page.view setFrame:NSMakeRect(all.origin.x - seen.origin.x, all.origin.y - seen.origin.y,
                                   all.size.width, all.size.height)];
    // Before it knows its height it has no colors either, and would flash white in a dark window.
    bool is_seen = page.height > 0 && seen.size.width > 0 && seen.size.height > 0;
    page.frame.hidden = !is_seen;
    if (!is_seen || !parent) return;
    if (!parent.isFlipped) seen.origin.y = NSHeight(parent.bounds) - NSMaxY(seen);
    page.frame.frame = seen;
}

uint32_t atrium_page_height(uint64_t key) {
    AtriumPage *page = pages[@(key)];
    return page ? (uint32_t)ceil(page.height) : 0;
}

void atrium_page_close(uint64_t key) {
    AtriumPage *page = pages[@(key)];
    [page close];
    [pages removeObjectForKey:@(key)];
}

size_t atrium_page_link(uint8_t *address, size_t address_len) {
    if (links.count == 0) return 0;
    NSData *next = [links.firstObject dataUsingEncoding:NSUTF8StringEncoding];
    [links removeObjectAtIndex:0];
    if (next.length > address_len) return 0;
    memcpy(address, next.bytes, next.length);
    return next.length;
}

void atrium_page_seen(uint64_t key, float *place, size_t place_len) {
    AtriumPage *page = pages[@(key)];
    NSView *parent = page.frame.superview;
    if (!parent || page.frame.hidden || place_len != 4) return;
    NSRect seen = page.frame.frame;
    if (!parent.isFlipped) seen.origin.y = NSHeight(parent.bounds) - NSMaxY(seen);
    place[0] = (float)seen.origin.x;
    place[1] = (float)seen.origin.y;
    place[2] = (float)seen.size.width;
    place[3] = (float)seen.size.height;
}
