// The Mac's own sheet for signing in somewhere else. It shares the sign-ins of the browser.
#import <AppKit/AppKit.h>
#import <AuthenticationServices/AuthenticationServices.h>
#include "consent.h"

extern void *blood_mac_nswindow(uint64_t host);

@interface AtriumConsent : NSObject <ASWebAuthenticationPresentationContextProviding>
@property(nonatomic) NSWindow *window;
@property(nonatomic) ASWebAuthenticationSession *session;
@property(nonatomic) NSString *address;
@property(nonatomic) bool is_over;
@end

@implementation AtriumConsent
- (ASPresentationAnchor)presentationAnchorForWebAuthenticationSession:
    (ASWebAuthenticationSession *)session {
    (void)session;
    return self.window;
}
@end

static AtriumConsent *current;

static NSString *text_of(const uint8_t *bytes, size_t len) {
    return [[NSString alloc] initWithBytes:bytes length:len encoding:NSUTF8StringEncoding];
}

// Ends the waiting of Blood, so that it asks for the answer.
static void wake(void) {
    [NSApp postEvent:[NSEvent otherEventWithType:NSEventTypeApplicationDefined location:NSZeroPoint
                                   modifierFlags:0 timestamp:0 windowNumber:0 context:nil
                                         subtype:0 data1:0 data2:0] atStart:NO];
}

uint32_t atrium_consent_open(uint64_t host, const uint8_t *page, size_t page_len,
                             const uint8_t *scheme, size_t scheme_len) {
    if (!NSThread.isMainThread) return 0;
    @autoreleasepool {
        NSURL *address = [NSURL URLWithString:text_of(page, page_len)];
        NSString *end = text_of(scheme, scheme_len);
        AtriumConsent *next = [AtriumConsent new];
        next.window = (__bridge NSWindow *)blood_mac_nswindow(host);
        if (!address || !end || !next.window) return 0;
        [current.session cancel];
        current = next;
        __weak AtriumConsent *weak = next;
        next.session = [[ASWebAuthenticationSession alloc] initWithURL:address
            callback:[ASWebAuthenticationSessionCallback callbackWithCustomScheme:end]
            completionHandler:^(NSURL *url, NSError *error) {
                (void)error;
                dispatch_async(dispatch_get_main_queue(), ^{
                    weak.address = url.absoluteString;
                    weak.is_over = true;
                    wake();
                });
            }];
        next.session.presentationContextProvider = next;
        return [next.session start] ? 1 : 0;
    }
}

int64_t atrium_consent_answer(uint8_t *address, size_t address_len) {
    if (!current.is_over) return 0;
    NSData *bytes = [current.address dataUsingEncoding:NSUTF8StringEncoding];
    current = nil;
    if (!bytes || bytes.length == 0 || bytes.length > address_len) return -1;
    memcpy(address, bytes.bytes, bytes.length);
    return (int64_t)bytes.length;
}
