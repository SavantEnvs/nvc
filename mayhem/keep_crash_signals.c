// mayhem/keep_crash_signals.c — linked into the FUZZ build of nvc only (never the test build).
//
// nvc's main() calls register_signal_handlers() (src/util.c), which installs a handler for
// SIGSEGV/SIGBUS/SIGILL/SIGFPE/SIGABRT/SIGTRAP that prints "*** Caught signal ***" plus a backtrace
// and then calls _exit(2). Under the fuzzer that turns every real crash (a SEGV, an ASan/UBSan
// abort, a failed assert) into an ordinary exit status 2, so neither AFL nor Mayhem can tell a
// crash from a clean "analysis failed" exit, and ASan's own SEGV report is replaced.
//
// This interposes sigaction() (environment, not project code) and declines to install a handler for
// those six fatal signals, leaving whatever the sanitizer runtime (or the default action) set up.
// Every other signal — including the SIGUSR2/suspend/resume signals nvc's GC and thread code use —
// is passed straight through to libc, so nvc's behaviour on non-crashing inputs is unchanged.
#define _GNU_SOURCE
#include <dlfcn.h>
#include <signal.h>
#include <stddef.h>

typedef int (*sigaction_fn)(int, const struct sigaction *, struct sigaction *);

int sigaction(int sig, const struct sigaction *act, struct sigaction *old)
{
   static sigaction_fn real = NULL;
   if (real == NULL)
      real = (sigaction_fn)dlsym(RTLD_NEXT, "sigaction");

   switch (sig) {
   case SIGSEGV: case SIGBUS: case SIGILL: case SIGFPE: case SIGABRT: case SIGTRAP:
      if (act != NULL && act->sa_handler != SIG_DFL && act->sa_handler != SIG_IGN)
         return real(sig, NULL, old);   // report the current disposition, keep it
      break;
   }
   return real(sig, act, old);
}
