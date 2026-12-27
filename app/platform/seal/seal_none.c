// Systems that Atrium does not encrypt mail on yet. It then says so in the window.
#include "seal.h"

uint32_t atrium_seal_is_there(void) { return 0; }

uint32_t atrium_seal_turn(const uint8_t *key, size_t key_len, const uint8_t *from, size_t from_len,
                          uint8_t *into, size_t into_len, uint32_t is_sealing) {
    (void)key; (void)key_len; (void)from; (void)from_len;
    (void)into; (void)into_len; (void)is_sealing;
    return 0;
}

size_t atrium_seal_machine(uint8_t *into, size_t into_len) {
    (void)into; (void)into_len;
    return 0;
}

size_t atrium_seal_lock(const uint8_t *secret, size_t secret_len, uint8_t *into, size_t into_len) {
    (void)secret; (void)secret_len; (void)into; (void)into_len;
    return 0;
}

size_t atrium_seal_unlock(const uint8_t *locked, size_t locked_len, uint8_t *into,
                          size_t into_len) {
    (void)locked; (void)locked_len; (void)into; (void)into_len;
    return 0;
}
