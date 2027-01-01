// What the web engine of each system has to do. Everything runs on the main thread.
#pragma once
#include <stddef.h>
#include <stdint.h>

// Loads a mail off screen, `width` points wide, and writes how it looks to a PNG at `path`.
// `html` and `script` come from `mail.blood`, and `script` runs where the mail cannot reach it.
// Returns its height in points, or 0 when this system has no web engine yet or it took too long.
uint32_t atrium_page_picture(const uint8_t *html, size_t html_len, const uint8_t *script,
                             size_t script_len, uint32_t is_dark, uint32_t width,
                             uint32_t wait_ms_max, const uint8_t *path, size_t path_len);

// Starts the web engine ahead of time, since the first mail would have to wait for it.
void atrium_page_warm(void);

// Puts a mail into the window `host` of Blood, hidden until it is placed. `key` names it from then
// on. While `is_held`, it fetches nothing from the internet: `atrium_page_place` ends that. Returns
// 1, or 0 when there is no web engine, no window on the screen, or no way to hold it yet.
uint32_t atrium_page_open(uint64_t host, uint64_t key, const uint8_t *html, size_t html_len,
                          const uint8_t *script, size_t script_len, uint32_t is_dark,
                          uint32_t is_held);

// Whether a mail can be held yet. The first call sets that up, and the window wakes when it is done.
uint32_t atrium_page_can_hold(void);

// Moves a mail. `place` is x, y, width and height in points from the top left of the window, and
// then the same four of the part that can be seen. Without a size there, the mail is hidden.
void atrium_page_place(uint64_t key, const float *place, size_t place_len);

// Keeps a mail ready that nobody has opened yet: laid out and painted, but out of sight. `place` is
// x, y, width and height of where it will be seen. `atrium_page_place` then shows it at once.
void atrium_page_park(uint64_t key, const float *place, size_t place_len);

// How tall the mail is at the width that it has, in points, or 0 while that is not known.
uint32_t atrium_page_height(uint64_t key);

void atrium_page_close(uint64_t key);

// Writes the address of the next link that was clicked. Returns its length, or 0 without one.
size_t atrium_page_link(uint8_t *address, size_t address_len);

// The same for a mail that is being written. It scrolls by itself, and takes the keyboard.
uint32_t atrium_page_edit(uint64_t host, uint64_t key, const uint8_t *html, size_t html_len,
                          const uint8_t *script, size_t script_len, uint32_t is_dark);

// Runs one of our own scripts in an editor.
void atrium_page_run(uint64_t key, const uint8_t *script, size_t script_len);

// Gives an editor the keyboard, once it is loaded. A `key` of 0 gives it back to the window.
void atrium_page_focus(uint64_t key);

// Writes what an editor said next. Returns its length, or 0 without anything. When there is no room
// for it, it stays the next one.
size_t atrium_page_said(uint64_t key, uint8_t *text, size_t text_len);

// The mail where the other button was pressed beside everything that the web engine has a menu for.
// Returns its key once, or 0 without one.
uint64_t atrium_page_asked(void);

// For the scenarios: writes x, y, width and height of what can be seen of a mail, as the system
// has it.
void atrium_page_seen(uint64_t key, float *place, size_t place_len);
