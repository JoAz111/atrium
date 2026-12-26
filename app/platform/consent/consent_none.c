// Systems without a sign-in here yet. The window says so.
#include "consent.h"

uint32_t atrium_consent_open(uint64_t host, const uint8_t *page, size_t page_len,
                             const uint8_t *scheme, size_t scheme_len) {
    (void)host; (void)page; (void)page_len; (void)scheme; (void)scheme_len;
    return 0;
}

int64_t atrium_consent_answer(uint8_t *address, size_t address_len) {
    (void)address; (void)address_len;
    return 0;
}
