// Systems without a look at files here yet. The app then shows the file in its folder.
#include "preview.h"

uint32_t atrium_preview_show(uint64_t host, const uint8_t *path, size_t path_len) {
    (void)host; (void)path; (void)path_len;
    return 0;
}

uint32_t atrium_preview_mark(const uint8_t *path, size_t path_len) {
    (void)path; (void)path_len;
    return 0;
}
