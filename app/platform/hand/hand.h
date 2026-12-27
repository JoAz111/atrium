// What the hand of each system has to do. Everything runs on the main thread.
#pragma once
#include <stddef.h>
#include <stdint.h>

// Takes hold of a window of Blood. Places are points from the top left of it. The keyboard, the
// mouse and the clipboard of whoever runs this stay theirs. The window is `w` by `h` points from then
// on, even if the screen is smaller.
// Returns 0 on a system where it cannot be done.
uint32_t atrium_hand_hold(uint64_t host, float w, float h);
// `kind` is 0 to move, 1 to press, 2 to drag and 3 to let go.
void atrium_hand_mouse(uint32_t kind, float x, float y);
// Two fingers on a trackpad. `by` is in points, and less than 0 goes down. `phase` is 1 for the
// first, 2 for those after it, and 4 for the end.
void atrium_hand_wheel(float x, float y, int32_t by, uint32_t phase);
// `letter` is the character that a key sends, 27 for Escape among them. `mods` is 1 with the command
// key, 2 with shift, and 3 with both.
void atrium_hand_key(uint32_t letter, uint32_t mods);
// Writes the text that was copied since it was last asked. Returns its length, or 0 without one.
size_t atrium_hand_copied(uint8_t *text, size_t text_len);
// Asks every web view that can be seen to say when it has taken in the mouse and drawn the result.
// `waits` counts those that have not said so yet.
void atrium_hand_ask(void);
uint32_t atrium_hand_waits(void);
// Blood's pictures of a window leave out the web views. This draws them into the PNG at `path`, and
// counts in `waits` until it is done.
void atrium_hand_draw(const uint8_t *path, size_t path_len);
