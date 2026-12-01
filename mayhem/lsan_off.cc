// Disable LeakSanitizer for every ASan-instrumented nvc binary (SPEC §6.2 item 15).
// nvc frees little at exit by design; leaks are not the bug class we fuzz for.
extern "C" int __lsan_is_turned_off() { return 1; }
