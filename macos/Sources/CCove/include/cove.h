// SPDX-License-Identifier: GPL-3.0-or-later
// Cove's Rust core (crates/cove-ffi): one call taking and giving JSON.
#pragma once

/// Calls `method` with `args` (JSON). Answers `{"ok": …}` or `{"error": "…"}`; free it with cove_free.
char *cove_call(const char *method, const char *args);
/// Frees an answer from cove_call.
void cove_free(char *answer);
