// Systems without menus of ours yet.
#include "menu.h"

uint32_t atrium_menu_watch(uint64_t host) { (void)host; return 0; }

void atrium_menu_fill(uint64_t host) { (void)host; }

void atrium_menu_add(const uint8_t *title, size_t title_len, uint32_t flags) {
    (void)title; (void)title_len; (void)flags;
}

uint32_t atrium_menu_show(uint64_t host) { (void)host; return 0; }

void atrium_menu_edit(uint64_t host) { (void)host; }
