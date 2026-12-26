// Compiled Dart looks for `self`, which browsers and Supabase have and Node does not. This must load first.
(globalThis as { self?: unknown }).self ??= globalThis;
