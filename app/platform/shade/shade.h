// What each system has to do so that the window follows its light and dark mode.
#pragma once
#include <stdint.h>

// Returns 1 when windows are dark, 0 when they are light, and 2 when this system cannot say it yet.
// It costs next to nothing, so it may be asked with every turn of the window. From the first call
// on, the window wakes up when it changes.
uint32_t atrium_shade_now(void);
