// Systems without such a connection of ours yet. They ask for new mail every now and then.
#include "tether.h"

uint32_t atrium_tether_is_there(void) { return 0; }

void atrium_tether_open(const uint8_t *host, size_t host_len, uint16_t port) {
    (void)host; (void)host_len; (void)port;
}

void atrium_tether_say(const uint8_t *text, size_t text_len) { (void)text; (void)text_len; }

int64_t atrium_tether_hear(uint8_t *text, size_t text_len, uint64_t wait_ms) {
    (void)text; (void)text_len; (void)wait_ms;
    return ATRIUM_TETHER_OVER;
}

void atrium_tether_wake(void) {}

void atrium_tether_close(void) {}
