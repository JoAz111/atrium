// What each system has to do for menus. Everything runs on the main thread.
#pragma once
#include <stddef.h>
#include <stdint.h>

// From now on, the window `host` of Blood hears when the other button is pressed, as `EV_DOWN` and
// `EV_UP` of that button. It may be called again at any time. Returns 0 when this system has no
// menus yet, or when nobody can see the window anyway.
// It also hears of every second press on its title bar, and the system does nothing with those.
uint32_t atrium_menu_watch(uint64_t host);

enum { ATRIUM_MENU_ON = 1, ATRIUM_MENU_APART = 2 };

// What the title bar of this system does when it is pressed twice, which somebody may have changed in
// its settings. Usually the window gets as large as the screen allows, and returns the next time.
void atrium_menu_fill(uint64_t host);

// Adds a line to the next menu: with a mark when it is on, and below a line when it is apart.
void atrium_menu_add(const uint8_t *title, size_t title_len, uint32_t flags);

// Opens that menu at the pointer, and waits until it is closed. Returns which line was chosen,
// counted from 1, or 0 for none of them.
uint32_t atrium_menu_show(uint64_t host);

// Opens the menu for the words in a field, which needs nothing more from us.
void atrium_menu_edit(uint64_t host);
