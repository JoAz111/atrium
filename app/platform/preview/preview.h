// What each system has to do for a look at a file.
#pragma once
#include <stddef.h>
#include <stdint.h>

// Shows a file above the window `host` of Blood, without another app. Only on the main thread.
// Returns 0 when this system cannot do it.
uint32_t atrium_preview_show(uint64_t host, const uint8_t *path, size_t path_len);

// Marks a file as one that came by mail, so that the system asks before it runs it. From any
// thread. Returns 0 when it could not be marked.
uint32_t atrium_preview_mark(const uint8_t *path, size_t path_len);
