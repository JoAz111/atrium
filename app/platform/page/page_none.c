// Systems without a web engine here yet. The app shows the simple document instead.
#include "page.h"

uint32_t atrium_page_picture(const uint8_t *html, size_t html_len, const uint8_t *script,
                             size_t script_len, uint32_t is_dark, uint32_t width,
                             uint32_t wait_ms_max, const uint8_t *path, size_t path_len) {
    (void)html; (void)html_len; (void)script; (void)script_len; (void)is_dark; (void)width;
    (void)wait_ms_max; (void)path; (void)path_len;
    return 0;
}

void atrium_page_warm(void) {}

uint32_t atrium_page_open(uint64_t host, uint64_t key, const uint8_t *html, size_t html_len,
                          const uint8_t *script, size_t script_len, uint32_t is_dark,
                          uint32_t is_held) {
    (void)is_held; (void)host; (void)key; (void)html; (void)html_len; (void)script; (void)script_len;
    (void)is_dark;
    return 0;
}

void atrium_page_place(uint64_t key, const float *place, size_t place_len) {
    (void)key; (void)place; (void)place_len;
}

void atrium_page_park(uint64_t key, const float *place, size_t place_len) {
    (void)key; (void)place; (void)place_len;
}

uint32_t atrium_page_height(uint64_t key) { (void)key; return 0; }

void atrium_page_close(uint64_t key) { (void)key; }

size_t atrium_page_link(uint8_t *address, size_t address_len) {
    (void)address; (void)address_len;
    return 0;
}

uint32_t atrium_page_edit(uint64_t host, uint64_t key, const uint8_t *html, size_t html_len,
                          const uint8_t *script, size_t script_len, uint32_t is_dark) {
    return atrium_page_open(host, key, html, html_len, script, script_len, is_dark, 0);
}

void atrium_page_run(uint64_t key, const uint8_t *script, size_t script_len) {
    (void)key; (void)script; (void)script_len;
}

void atrium_page_focus(uint64_t key) { (void)key; }

size_t atrium_page_said(uint64_t key, uint8_t *text, size_t text_len) {
    (void)key; (void)text; (void)text_len;
    return 0;
}

uint64_t atrium_page_asked(void) { return 0; }

void atrium_page_seen(uint64_t key, float *place, size_t place_len) {
    (void)key; (void)place; (void)place_len;
}

uint32_t atrium_page_can_hold(void) { return 0; }
