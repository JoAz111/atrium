// Systems without a hand here yet. Scenarios that need one are left out there.
#include "hand.h"

uint32_t atrium_hand_hold(uint64_t host, float w, float h) {
    (void)host; (void)w; (void)h;
    return 0;
}

void atrium_hand_mouse(uint32_t kind, float x, float y) { (void)kind; (void)x; (void)y; }

void atrium_hand_twice(float x, float y) { (void)x; (void)y; }

uint32_t atrium_hand_fills(void) { return 0; }

void atrium_hand_wheel(float x, float y, int32_t by, uint32_t phase) {
    (void)x; (void)y; (void)by; (void)phase;
}

void atrium_hand_key(uint32_t letter, uint32_t mods) { (void)letter; (void)mods; }

size_t atrium_hand_copied(uint8_t *text, size_t text_len) {
    (void)text; (void)text_len;
    return 0;
}

void atrium_hand_choose(const uint8_t *title, size_t title_len) { (void)title; (void)title_len; }

size_t atrium_hand_menu(uint8_t *text, size_t text_len) {
    (void)text; (void)text_len;
    return 0;
}

void atrium_hand_ask(void) {}

uint32_t atrium_hand_waits(void) { return 0; }

void atrium_hand_draw(const uint8_t *path, size_t path_len) { (void)path; (void)path_len; }
