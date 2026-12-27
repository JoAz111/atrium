// What each system has to do so that mail is encrypted on its disk. From any thread.
#pragma once
#include <stddef.h>
#include <stdint.h>

// Whether this system can do the rest.
uint32_t atrium_seal_is_there(void);

// AES-256 on whole blocks, each by itself. Both sizes are the same. Returns 0 when it failed.
uint32_t atrium_seal_turn(const uint8_t *key, size_t key_len, const uint8_t *from, size_t from_len,
                          uint8_t *into, size_t into_len, uint32_t is_sealing);

// What is always the same on this computer, and different on every other. Returns its size.
size_t atrium_seal_machine(uint8_t *into, size_t into_len);

// Makes a key in the chip, and locks a secret with it. Returns the size of what it wrote, or 0 when
// there is no such chip or no room. Nobody is asked for a finger or a password.
size_t atrium_seal_lock(const uint8_t *secret, size_t secret_len, uint8_t *into, size_t into_len);

// Turns that back into the secret. Returns its size, or 0. Only ever give it exactly what
// `atrium_seal_lock` wrote on this same computer: a damaged key once crashed the chip of an M1, and
// macOS with it.
size_t atrium_seal_unlock(const uint8_t *locked, size_t locked_len, uint8_t *into, size_t into_len);
