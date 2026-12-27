// What each system has to do so that the app goes on without its window. Everything runs on the
// main thread.
#pragma once
#include <stddef.h>
#include <stdint.h>

// Closing the window `host` of Blood only hides the app from now on. Quitting still ends it. It may
// be called again at any time, and then sees to it that this is still so.
// Returns 0 when this system cannot do it yet, or when nobody can see the window anyway.
uint32_t atrium_stay_keep(uint64_t host);

uint32_t atrium_stay_is_hidden(void);

// Says why the app cannot start, before there is a window, and waits until somebody has read it.
// Returns 0 when this system cannot do it yet.
uint32_t atrium_stay_admit(const uint8_t *title, size_t title_len, const uint8_t *why,
                           size_t why_len);
