// What each system has to do for a sign-in. Everything runs on the main thread.
#pragma once
#include <stddef.h>
#include <stdint.h>

// Shows `page` in the browser that the system has for this, above the window `host` of Blood. It is
// over when the page leads to an address with `scheme`. One that is still open is closed first.
// Returns 0 when this system cannot do it yet.
uint32_t atrium_consent_open(uint64_t host, const uint8_t *page, size_t page_len,
                             const uint8_t *scheme, size_t scheme_len);

// Writes the address that the page led to, once. Returns its length, 0 while there is none, or -1
// when it was closed before.
int64_t atrium_consent_answer(uint8_t *address, size_t address_len);
