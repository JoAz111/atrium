// The system itself connects, encrypts and checks the certificate. It also notices first when a
// network is gone, such as after sleep, so that nobody waits on a connection that is dead.
#import <Foundation/Foundation.h>
#import <Network/Network.h>
#include "tether.h"

// Whoever does not take what was said for so long does not want it.
static size_t const WAITING_BYTES_MAX = 1 << 20;
static uint32_t const PIECE_BYTES_MAX = 1 << 16;

static NSCondition *gate;
static dispatch_queue_t queue;
// All of these only while holding `gate`.
static nw_connection_t line;
static NSMutableData *heard;
static BOOL is_over = YES;
static BOOL is_woken;

static void prepare(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        gate = [NSCondition new];
        heard = [NSMutableData new];
        queue = dispatch_queue_create("app.atrium.tether", DISPATCH_QUEUE_SERIAL);
    });
}

// An old connection may still report something, which means nothing any more.
static void end(nw_connection_t of) {
    [gate lock];
    if (line == of) is_over = YES;
    [gate broadcast];
    [gate unlock];
}

static void listen_to(nw_connection_t from) {
    nw_connection_receive(from, 1, PIECE_BYTES_MAX, ^(dispatch_data_t data,
        nw_content_context_t context, bool is_complete, nw_error_t error) {
        (void)context;
        [gate lock];
        BOOL is_mine = line == from;
        if (is_mine && data) [heard appendData:(NSData *)data];
        BOOL goes_on = is_mine && !error && !is_complete && heard.length <= WAITING_BYTES_MAX;
        if (is_mine && !goes_on) is_over = YES;
        [gate broadcast];
        [gate unlock];
        if (goes_on) listen_to(from);
    });
}

uint32_t atrium_tether_is_there(void) { return 1; }

void atrium_tether_close(void) {
    prepare();
    [gate lock];
    nw_connection_t old = line;
    line = nil;
    is_over = YES;
    heard.length = 0;
    [gate broadcast];
    [gate unlock];
    if (old) nw_connection_cancel(old);
}

void atrium_tether_open(const uint8_t *host, size_t host_len, uint16_t port) {
    atrium_tether_close();
    @autoreleasepool {
        NSString *name = [[NSString alloc] initWithBytes:host length:host_len
                                                encoding:NSUTF8StringEncoding];
        if (name.length == 0) return;
        NSString *service = [NSString stringWithFormat:@"%u", port];
        nw_endpoint_t place = nw_endpoint_create_host(name.UTF8String, service.UTF8String);
        // As it comes, this checks the certificate and the name in it.
        nw_parameters_t ways = nw_parameters_create_secure_tcp(
            NW_PARAMETERS_DEFAULT_CONFIGURATION, NW_PARAMETERS_DEFAULT_CONFIGURATION);
        nw_connection_t fresh = nw_connection_create(place, ways);
        if (!fresh) return;
        nw_connection_set_queue(fresh, queue);
        __weak nw_connection_t weak = fresh;
        nw_connection_set_state_changed_handler(fresh, ^(nw_connection_state_t state,
            nw_error_t error) {
            (void)error;
            nw_connection_t from = weak;
            if (!from) return;
            if (state == nw_connection_state_ready) listen_to(from);
            if (state == nw_connection_state_failed) end(from);
            if (state == nw_connection_state_cancelled) end(from);
        });
        nw_connection_set_viability_changed_handler(fresh, ^(bool is_viable) {
            nw_connection_t from = weak;
            if (from && !is_viable) end(from);
        });
        [gate lock];
        line = fresh;
        is_over = NO;
        [gate unlock];
        nw_connection_start(fresh);
    }
}

void atrium_tether_say(const uint8_t *text, size_t text_len) {
    prepare();
    [gate lock];
    nw_connection_t to = line;
    [gate unlock];
    if (!to || text_len == 0) return;
    dispatch_data_t data = dispatch_data_create(text, text_len, queue,
                                                DISPATCH_DATA_DESTRUCTOR_DEFAULT);
    nw_connection_send(to, data, NW_CONNECTION_DEFAULT_MESSAGE_CONTEXT, true,
                       ^(nw_error_t error) { if (error) end(to); });
}

int64_t atrium_tether_hear(uint8_t *text, size_t text_len, uint64_t wait_ms) {
    prepare();
    @autoreleasepool {
        NSDate *until = [NSDate dateWithTimeIntervalSinceNow:(double)wait_ms / 1000];
        [gate lock];
        // Ends: with `until` at the latest.
        while (!is_woken && !is_over && heard.length == 0) {
            if (![gate waitUntilDate:until]) break;
        }
        int64_t answer = ATRIUM_TETHER_NOTHING;
        if (is_woken) {
            is_woken = NO;
            answer = ATRIUM_TETHER_WOKEN;
        } else if (heard.length > 0) {
            size_t count = MIN(text_len, heard.length);
            memcpy(text, heard.bytes, count);
            [heard replaceBytesInRange:NSMakeRange(0, count) withBytes:NULL length:0];
            answer = (int64_t)count;
        } else if (is_over) {
            answer = ATRIUM_TETHER_OVER;
        }
        [gate unlock];
        return answer;
    }
}

void atrium_tether_wake(void) {
    prepare();
    [gate lock];
    is_woken = YES;
    [gate broadcast];
    [gate unlock];
}
