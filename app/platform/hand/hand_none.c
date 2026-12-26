// Systems without a hand here yet. Scenarios that need one are left out there.
#include "hand.h"

uint32_t atrium_hand_hold(uint64_t host) { (void)host; return 0; }

void atrium_hand_mouse(uint32_t kind, float x, float y) { (void)kind; (void)x; (void)y; }

void atrium_hand_wheel(float x, float y, int32_t by, uint32_t phase) {
    (void)x; (void)y; (void)by; (void)phase;
}

void atrium_hand_key(uint32_t letter, uint32_t is_command) { (void)letter; (void)is_command; }

size_t atrium_hand_copied(uint8_t *text, size_t text_len) {
    (void)text; (void)text_len;
    return 0;
}

void atrium_hand_ask(void) {}

uint32_t atrium_hand_waits(void) { return 0; }
