// What each system has to do for a connection that stays open. There is one at a time. Every function
// may be called from any thread.
#pragma once
#include <stddef.h>
#include <stdint.h>

// Returns 0 when this system cannot do it yet.
uint32_t atrium_tether_is_there(void);

// Starts to connect to `host`, and closes the connection from before. Nothing is sent before the
// system made sure that it is really this host, and nobody else can read along.
void atrium_tether_open(const uint8_t *host, size_t host_len, uint16_t port);

// Sends this as soon as it is connected.
void atrium_tether_say(const uint8_t *text, size_t text_len);

enum { ATRIUM_TETHER_NOTHING = 0, ATRIUM_TETHER_OVER = -1, ATRIUM_TETHER_WOKEN = -2 };

// Waits for what the server says, and writes it down. Returns its length, or one of the above: when
// nothing came for `wait_ms`, when the connection is over, or when somebody called `wake`.
int64_t atrium_tether_hear(uint8_t *text, size_t text_len, uint64_t wait_ms);

// Ends the wait of `hear`, or else the next one.
void atrium_tether_wake(void);

void atrium_tether_close(void);
