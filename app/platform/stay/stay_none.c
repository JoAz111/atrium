// Systems where closing the window still ends the app.
#include "stay.h"

uint32_t atrium_stay_keep(uint64_t host) { (void)host; return 0; }

uint32_t atrium_stay_is_hidden(void) { return 0; }

uint32_t atrium_stay_admit(const uint8_t *title, size_t title_len, const uint8_t *why,
                           size_t why_len) {
    (void)title; (void)title_len; (void)why; (void)why_len;
    return 0;
}
