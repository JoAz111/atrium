// Systems where closing the window still ends the app.
#include "stay.h"

uint32_t atrium_stay_keep(uint64_t host) { (void)host; return 0; }

uint32_t atrium_stay_is_hidden(void) { return 0; }
