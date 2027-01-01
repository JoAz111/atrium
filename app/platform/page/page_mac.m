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
// An editor that nobody listens to is broken, and does not fill the memory.
static NSUInteger const SAID_COUNT_MAX = 1024;

static NSString *text_of(const uint8_t *bytes, size_t len) {
    return [[NSString alloc] initWithBytes:bytes length:len encoding:NSUTF8StringEncoding];
}

static NSMutableDictionary<NSNumber *, id> *pages;
// Views of mails that were closed. A new one takes 50 ms and more, as WebKit starts a process for
// it and tells that about every font, and all the while the window stands still.
static NSUInteger const SPARE_COUNT_MAX = 6;
static NSMutableArray *spare;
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
// An editor scrolls by itself.
@property(nonatomic) bool is_editor;
@end
@implementation AtriumFrame
- (BOOL)isFlipped { return YES; }
- (NSView *)hitTest:(NSPoint)point {
    bool is_wheel = NSApp.currentEvent.type == NSEventTypeScrollWheel;
    return is_wheel && !self.is_editor ? nil : [super hitTest:point];
}
@end

// Nothing that a mail loads is written down, and no server can tell by a cookie who reads it.
static WKWebsiteDataStore *data_store(void) {
    static WKWebsiteDataStore *store;
    if (store) return store;
    store = WKWebsiteDataStore.nonPersistentDataStore;
    [store.httpCookieStore setCookiePolicy:WKCookiePolicyDisallow completionHandler:nil];
    return store;
}

// What Blood draws. Only mails that wait to be opened are below it.
static NSView *drawing_of(NSWindow *window) {
    for (NSView *view in window.contentView.subviews) {
        if (![view isKindOfClass:AtriumFrame.class]) return view;
    }
    return nil;
}

// Gives the keyboard back to what Blood draws.
static bool leave(NSWindow *window) {
    NSView *drawing = drawing_of(window);
    return drawing && [window makeFirstResponder:drawing];
}

// Text can be selected and copied. All other keys belong to the window, except in an editor.
@interface AtriumWebView : WKWebView
@property(nonatomic) bool is_editor;
@end
// Where somebody wants a menu that is ours.
static __weak AtriumWebView *asked;
@implementation AtriumWebView
- (void)keyDown:(NSEvent *)event {
    bool is_command = event.modifierFlags & NSEventModifierFlagCommand;
    if (is_command || self.is_editor) { [super keyDown:event]; return; }
    if (leave(self.window)) [NSApp postEvent:event atStart:YES];
}
- (void)willOpenMenu:(NSMenu *)menu withEvent:(NSEvent *)event {
    [super willOpenMenu:menu withEvent:event];
    // What a browser offers, and a mail has no use for.
    NSArray<NSString *> *needless = @[
        @"GoBack", @"GoForward", @"Reload", @"Stop", @"OpenLinkInNewWindow", @"DownloadLinkedFile",
        @"OpenImageInNewWindow", @"DownloadImage", @"OpenMediaInNewWindow", @"DownloadMedia",
        @"OpenFrameInNewWindow", @"InspectElement",
    ];
    for (NSMenuItem *item in menu.itemArray.copy) {
        NSString *name = [item.identifier stringByReplacingOccurrencesOfString:
            @"WKMenuItemIdentifier" withString:@""];
        if (name && [needless containsObject:name]) [menu removeItem:item];
    }
    bool is_useful = false;
    for (NSMenuItem *item in menu.itemArray) if (!item.isSeparatorItem) is_useful = true;
    if (is_useful) return;
    // Between the words, it is the mail that was meant, and the app knows what to do with one.
    [menu removeAllItems];
    asked = self;
    wake();
}
@end

// Not documented, so it is asked for before it is used.
@interface WKWebView (AtriumClip)
- (void)_setClipsToVisibleRect:(BOOL)clips;
@end

// No sender may hear of a mail that nobody has opened. So its pictures from the internet are held
// back by these rules, and fetched once it is shown. Without the rules nothing is made ready.
static WKContentRuleList *holding;
static NSString *const HOLDING =
    @"[{\"trigger\":{\"url-filter\":\"^https?:\"},\"action\":{\"type\":\"block\"}},"
     "{\"trigger\":{\"url-filter\":\"^wss?:\"},\"action\":{\"type\":\"block\"}},"
     "{\"trigger\":{\"url-filter\":\"^ftp:\"},\"action\":{\"type\":\"block\"}}]";
// A web engine asks again only for what is written anew. It remembers for a while that a picture
// behind something else was held back, by its address. A `#` at the end makes that another one, and
// no server ever hears of it.
static NSString *const FETCH =
    @"const address = /url\\(\\s*(['\"]?)(https?:[^'\")#]*)\\1\\s*\\)/gi;"
    "const anew = css => css.replace(address, 'url($1$2#$1)');"
    "const names = ['srcset', 'src', 'poster', 'background', 'style'];"
    "for (const e of document.querySelectorAll(names.map(name => `[${name}]`).join()))"
    "  for (const name of names) {"
    "    const value = e.getAttribute(name);"
    "    if (!value || !/https?:/i.test(value)) continue;"
    "    const next = name === 'style' ? anew(value)"
    "      : name === 'background' && !value.includes('#') ? value + '#' : value;"
    "    e.removeAttribute(name); e.setAttribute(name, next);"
    "  }"
    "for (const e of document.querySelectorAll('svg image')) {"
    "  const value = e.href.baseVal; e.href.baseVal = ''; e.href.baseVal = value;"
    "}"
    "for (const e of document.querySelectorAll('style'))"
    "  if (/https?:/i.test(e.textContent)) e.textContent = anew(e.textContent);";

static void learn_to_hold(void) {
    static bool has_started;
    if (has_started) return;
    has_started = true;
    NSURL *place = [NSURL fileURLWithPath:[NSTemporaryDirectory()
        stringByAppendingPathComponent:@"atrium-rules"]];
    [[WKContentRuleListStore storeWithURL:place]
        compileContentRuleListForIdentifier:@"holding" encodedContentRuleList:HOLDING
                          completionHandler:^(WKContentRuleList *list, NSError *error) {
        (void)error;
        holding = list;
        wake();
    }];
}

@interface AtriumPage : NSObject <WKNavigationDelegate, WKScriptMessageHandler>
@property(nonatomic) AtriumWebView *view;
@property(nonatomic) AtriumFrame *frame;
@property(nonatomic) bool is_loaded, is_wanted;
@property(nonatomic) double height;
@property(nonatomic) NSMutableArray<NSString *> *said;
// What it was last asked to load. Until that is there, whatever comes is about the mail before.
@property(nonatomic) WKNavigation *wanted;
@property(nonatomic) bool is_there;
// Whether it waits below what Blood draws, laid out and painted, until somebody opens it.
@property(nonatomic) bool is_parked;
// Whether its pictures from the internet are held back.
@property(nonatomic) bool is_held;
@end

@implementation AtriumPage
- (instancetype)initWithWidth:(CGFloat)width script:(NSString *)script isDark:(bool)is_dark {
    if (!(self = [super init])) return nil;
    WKWebViewConfiguration *c = [WKWebViewConfiguration new];
    c.websiteDataStore = data_store();
    c.defaultWebpagePreferences.allowsContentJavaScript = NO;
    WKContentWorld *ours = WKContentWorld.defaultClientWorld;
    [c.userContentController addScriptMessageHandler:self contentWorld:ours name:HEIGHT_NAME];
    _view = [[AtriumWebView alloc] initWithFrame:NSMakeRect(0, 0, width, 600) configuration:c];
    _view.navigationDelegate = self;
    [self dress:script isDark:is_dark];
    _view.underPageBackgroundColor = NSColor.clearColor;
    _view.wantsLayer = YES;
    _view.layer.cornerRadius = CORNER;
    _view.layer.masksToBounds = YES;
    return self;
}
- (void)dress:(NSString *)script isDark:(bool)is_dark {
    WKUserContentController *c = self.view.configuration.userContentController;
    [c removeAllUserScripts];
    [c addUserScript:[[WKUserScript alloc]
          initWithSource:[TELL stringByAppendingString:script]
           injectionTime:WKUserScriptInjectionTimeAtDocumentEnd
        forMainFrameOnly:YES
          inContentWorld:WKContentWorld.defaultClientWorld]];
    // Some mails bring their own dark design, and ask the system which one to use.
    self.view.appearance = [NSAppearance appearanceNamed:
        is_dark ? NSAppearanceNameDarkAqua : NSAppearanceNameAqua];
}
- (void)hold {
    if (!self.is_held) {
        [self.view.configuration.userContentController addContentRuleList:holding];
    }
    self.is_held = true;
}
- (void)let_through {
    self.is_held = false;
    [self.view.configuration.userContentController removeAllContentRuleLists];
}
- (void)fetch_pictures {
    if (!self.is_held) return;
    [self let_through];
    [self run:FETCH];
}
- (void)load:(NSString *)html {
    self.height = 0;
    self.is_loaded = self.is_there = false;
    self.wanted = [self.view loadHTMLString:html baseURL:nil];
}
- (void)take_keyboard {
    self.is_wanted = !self.is_loaded;
    if (!self.is_loaded) return;
    [self.view.window makeFirstResponder:self.view];
    if (self.view.is_editor) [self run:@"atriumDo('focus')"];
}
- (void)run:(NSString *)script {
    [self.view evaluateJavaScript:script inFrame:nil
                   inContentWorld:WKContentWorld.defaultClientWorld completionHandler:nil];
}
- (void)let_go {
    // The keyboard would otherwise belong to nobody.
    NSResponder *holder = self.view.window.firstResponder;
    bool is_view = [holder isKindOfClass:NSView.class];
    if (is_view && [(NSView *)holder isDescendantOf:self.view]) leave(self.view.window);
    self.is_wanted = false;
}
- (void)close {
    [self let_go];
    // The web view holds on to whoever hears its messages, so this has to let go of it.
    [self.view.configuration.userContentController removeAllScriptMessageHandlers];
    self.view.navigationDelegate = nil;
    [self.view stopLoading];
    [self.frame removeFromSuperview];
}
- (void)userContentController:(WKUserContentController *)controller
      didReceiveScriptMessage:(WKScriptMessage *)message {
    (void)controller;
    if ([message.body isKindOfClass:NSString.class] && self.view.is_editor) {
        if (self.said.count < SAID_COUNT_MAX) [self.said addObject:message.body];
        wake();
    }
    if (![message.body isKindOfClass:NSNumber.class]) return;
    double height = self.is_there ? [message.body doubleValue] : 0;
    if (!(height > 0) || height == self.height) return;
    self.height = MIN(height, HEIGHT_MAX);
    wake();
}
- (void)webView:(WKWebView *)view
    decidePolicyForNavigationAction:(WKNavigationAction *)action
                    decisionHandler:(void (^)(WKNavigationActionPolicy))decide {
    (void)view;
    NSString *address = action.request.URL.absoluteString;
    bool is_click = action.navigationType == WKNavigationTypeLinkActivated;
    // Our own load is the only one that goes to an empty address by itself.
    bool is_ours = action.navigationType == WKNavigationTypeOther
        && action.targetFrame.isMainFrame && [address isEqualToString:@"about:blank"];
    decide(is_ours ? WKNavigationActionPolicyAllow : WKNavigationActionPolicyCancel);
    if (is_click && address && links.count < LINKS_COUNT_MAX) {
        [links addObject:address];
        wake();
    }
}
- (void)webView:(WKWebView *)view didCommitNavigation:(WKNavigation *)navigation {
    (void)view;
    if (navigation == self.wanted) self.is_there = true;
}
- (void)webView:(WKWebView *)view didFinishNavigation:(WKNavigation *)navigation {
    (void)view;
    if (navigation != self.wanted) return;
    self.is_loaded = true;
    if (self.is_wanted) [self take_keyboard];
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
        [page load:mail];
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
    if (spare || !NSThread.isMainThread) return;
    @autoreleasepool {
        learn_to_hold();
        spare = [NSMutableArray new];
        AtriumPage *page = [[AtriumPage alloc] initWithWidth:600 script:@"" isDark:false];
        [page load:@""];
        [spare addObject:page];
    }
}

uint32_t atrium_page_can_hold(void) {
    if (!NSThread.isMainThread) return 0;
    @autoreleasepool { learn_to_hold(); }
    return holding != nil;
}

// Brings a page above what Blood draws. A mail stays below what Blood draws above everything, such
// as the panel for a new mail.
static void raise_page(AtriumPage *page, NSWindow *window) {
    NSView *over = nil;
    for (NSView *view in window.contentView.subviews) {
        if ([view isKindOfClass:NSClassFromString(@"UiOverlayMetalView")]) over = view;
    }
    if (page.view.is_editor) over = nil;
    [window.contentView addSubview:page.frame
                        positioned:over ? NSWindowBelow : NSWindowAbove relativeTo:over];
    page.is_parked = false;
}

static uint32_t open_page(uint64_t host, uint64_t key, const uint8_t *html, size_t html_len,
                          const uint8_t *script, size_t script_len, uint32_t is_dark,
                          bool is_held, bool is_editor) {
    if (!NSThread.isMainThread || (is_held && !holding)) return 0;
    @autoreleasepool {
        NSWindow *window = (__bridge NSWindow *)blood_mac_nswindow(host);
        NSString *mail = text_of(html, html_len);
        NSString *ours = text_of(script, script_len);
        if (!window || !mail || !ours || pages.count >= PAGES_COUNT_MAX) return 0;
        if (!pages) pages = [NSMutableDictionary new];
        if (!links) links = [NSMutableArray new];
        if (pages[@(key)]) return 1;
        AtriumPage *page = is_editor ? nil : spare.lastObject;
        if (page) {
            [spare removeLastObject];
            [page dress:ours isDark:is_dark != 0];
        } else page = [[AtriumPage alloc] initWithWidth:600 script:ours isDark:is_dark != 0];
        if (!page.frame) page.frame = [[AtriumFrame alloc] initWithFrame:NSZeroRect];
        page.frame.clipsToBounds = YES;
        page.frame.hidden = YES;
        page.frame.is_editor = is_editor;
        page.view.is_editor = is_editor;
        // Without this it paints all of a mail, however long, and not only what can be seen.
        if (!is_editor && [page.view respondsToSelector:@selector(_setClipsToVisibleRect:)]) {
            [page.view _setClipsToVisibleRect:YES];
        }
        if (is_editor) {
            page.said = [NSMutableArray new];
            page.view.layer.cornerRadius = 0;
        }
        [page.frame addSubview:page.view];
        raise_page(page, window);
        pages[@(key)] = page;
        // The mail that was here before may never have been opened, so nothing is fetched for it.
        if (is_held) [page hold]; else [page let_through];
        [page load:mail];
        return 1;
    }
}

uint32_t atrium_page_open(uint64_t host, uint64_t key, const uint8_t *html, size_t html_len,
                          const uint8_t *script, size_t script_len, uint32_t is_dark,
                          uint32_t is_held) {
    return open_page(host, key, html, html_len, script, script_len, is_dark, is_held != 0, false);
}

uint32_t atrium_page_edit(uint64_t host, uint64_t key, const uint8_t *html, size_t html_len,
                          const uint8_t *script, size_t script_len, uint32_t is_dark) {
    return open_page(host, key, html, html_len, script, script_len, is_dark, false, true);
}

void atrium_page_run(uint64_t key, const uint8_t *script, size_t script_len) {
    AtriumPage *page = pages[@(key)];
    NSString *ours = text_of(script, script_len);
    if (!page.view.is_editor || !ours) return;
    [page run:ours];
}

void atrium_page_focus(uint64_t key) {
    if (key != 0) { [pages[@(key)] take_keyboard]; return; }
    for (AtriumPage *page in pages.allValues) {
        page.is_wanted = false;
        if (page.view.is_editor) leave(page.view.window);
    }
}

size_t atrium_page_said(uint64_t key, uint8_t *text, size_t text_len) {
    AtriumPage *page = pages[@(key)];
    NSData *next = [page.said.firstObject dataUsingEncoding:NSUTF8StringEncoding];
    if (!next || next.length > text_len) return next.length;
    [page.said removeObjectAtIndex:0];
    memcpy(text, next.bytes, next.length);
    return next.length;
}

void atrium_page_place(uint64_t key, const float *place, size_t place_len) {
    AtriumPage *page = pages[@(key)];
    if (!page || place_len != 8) return;
    [page fetch_pictures];
    NSRect all = NSMakeRect(place[0], place[1], place[2], place[3]);
    NSRect seen = NSIntersectionRect(all, NSMakeRect(place[4], place[5], place[6], place[7]));
    NSView *parent = page.frame.superview;
    // Out of sight it keeps its width, as its height depends on that.
    [page.view setFrame:NSMakeRect(all.origin.x - seen.origin.x, all.origin.y - seen.origin.y,
                                   all.size.width, all.size.height)];
    // Before it knows its height it has no colors either, and would flash white in a dark window.
    bool is_seen = page.height > 0 && seen.size.width > 0 && seen.size.height > 0;
    if (page.is_parked && is_seen) raise_page(page, page.frame.window);
    page.frame.hidden = !is_seen;
    if (!is_seen || !parent) return;
    if (!parent.isFlipped) seen.origin.y = NSHeight(parent.bounds) - NSMaxY(seen);
    page.frame.frame = seen;
    // An editor stands in such a panel. Blood may have made that place only now.
    if (page.frame.is_editor && parent.subviews.lastObject != page.frame) {
        NSResponder *holder = page.view.window.firstResponder;
        bool is_view = [holder isKindOfClass:NSView.class];
        bool is_held = is_view && [(NSView *)holder isDescendantOf:page.view];
        [parent addSubview:page.frame positioned:NSWindowAbove relativeTo:nil];
        if (is_held) [page.view.window makeFirstResponder:page.view];
    }
}

void atrium_page_park(uint64_t key, const float *place, size_t place_len) {
    AtriumPage *page = pages[@(key)];
    NSView *parent = page.frame.superview;
    NSView *drawing = drawing_of(page.frame.window);
    if (!parent || !drawing || page.view.is_editor || place_len != 4) return;
    NSRect at = NSMakeRect(place[0], place[1], place[2], place[3]);
    // A web engine paints only what is in a window and not hidden, so it lies behind the drawing.
    [page.view setFrame:NSMakeRect(0, 0, NSWidth(at), MAX(page.height, NSHeight(at)))];
    if (!parent.isFlipped) at.origin.y = NSHeight(parent.bounds) - NSMaxY(at);
    page.frame.frame = at;
    page.frame.hidden = NO;
    if (page.is_parked) return;
    [page let_go];
    [parent addSubview:page.frame positioned:NSWindowBelow relativeTo:drawing];
    page.is_parked = true;
}

uint32_t atrium_page_height(uint64_t key) {
    AtriumPage *page = pages[@(key)];
    return page ? (uint32_t)ceil(page.height) : 0;
}

void atrium_page_close(uint64_t key) {
    AtriumPage *page = pages[@(key)];
    if (!page) return;
    [pages removeObjectForKey:@(key)];
    if (page.view.is_editor || spare.count >= SPARE_COUNT_MAX) { [page close]; return; }
    if (!spare) spare = [NSMutableArray new];
    [page let_go];
    page.frame.hidden = YES;
    // Nothing of the mail stays behind, and none of its pictures go on loading.
    [page load:@""];
    [spare insertObject:page atIndex:0];
}

size_t atrium_page_link(uint8_t *address, size_t address_len) {
    if (links.count == 0) return 0;
    NSData *next = [links.firstObject dataUsingEncoding:NSUTF8StringEncoding];
    [links removeObjectAtIndex:0];
    if (next.length > address_len) return 0;
    memcpy(address, next.bytes, next.length);
    return next.length;
}

uint64_t atrium_page_asked(void) {
    AtriumWebView *view = asked;
    asked = nil;
    if (!view) return 0;
    for (NSNumber *key in pages) {
        if (((AtriumPage *)pages[key]).view == view) return key.unsignedLongLongValue;
    }
    return 0;
}

void atrium_page_seen(uint64_t key, float *place, size_t place_len) {
    AtriumPage *page = pages[@(key)];
    NSView *parent = page.frame.superview;
    if (!parent || page.frame.hidden || page.is_parked || place_len != 4) return;
    NSRect seen = page.frame.frame;
    if (!parent.isFlipped) seen.origin.y = NSHeight(parent.bounds) - NSMaxY(seen);
    place[0] = (float)seen.origin.x;
    place[1] = (float)seen.origin.y;
    place[2] = (float)seen.size.width;
    place[3] = (float)seen.size.height;
}
