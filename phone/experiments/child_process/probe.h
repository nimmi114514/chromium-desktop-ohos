#ifndef PHONE_EXPERIMENTS_CHILD_PROCESS_PROBE_H
#define PHONE_EXPERIMENTS_CHILD_PROCESS_PROBE_H

#include <stddef.h>
#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

// Call on a worker thread. A 256-byte buffer holds the full status line.
// Returns true if a Start API accepted a launch, regardless of IPC or
// isolation results. An isolated request never tries an ordinary launch.
bool RunChildProbe(char *out, size_t capacity, bool isolated);

#ifdef __cplusplus
}
#endif

#endif
