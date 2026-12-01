#!/usr/bin/env bash
#
# mayhem/build.sh — build nvc twice, out of tree under the gitignored build/ dir:
#   build/fuzz  nvc compiled with afl-clang-fast (AFL++ edge instrumentation, so Mayhem fuzzes it as an
#               `afl: true` target with real coverage) + ASan+UBSan (halting) + DWARF 3: the fuzzed CLI
#               (`build/fuzz/bin/nvc`) plus the standard libraries it bootstraps itself
#               (build/fuzz/lib/{std,ieee,nvc,...}). mayhem/keep_crash_signals.c is linked in so nvc's own
#               fatal-signal handler (which turns every crash into `_exit(2)`) does not hide crashes.
#   build/test  nvc with upstream's normal flags + its check-based unit test suite (bin/unit_test),
#               which mayhem/test.sh runs.
# --disable-llvm keeps the JIT on nvc's own interpreter, so no LLVM toolchain is needed.
# Re-runnable and offline: configure runs once per build dir, make is incremental.
set -euo pipefail
[ -n "${SOURCE_DATE_EPOCH:-}" ] || unset SOURCE_DATE_EPOCH

: "${SANITIZER_FLAGS=-fsanitize=address,undefined -fno-sanitize-recover=all -fno-omit-frame-pointer}"
: "${DEBUG_FLAGS:=-g -gdwarf-3}"
: "${CC:=clang}" ; : "${CXX:=clang++}" ; : "${LIB_FUZZING_ENGINE:=-fsanitize=fuzzer}"
: "${AFL_CC:=afl-clang-fast}" ; : "${AFL_CXX:=afl-clang-fast++}"
: "${MAYHEM_JOBS:=$(nproc)}"
: "${COVERAGE_FLAGS=}"
export SANITIZER_FLAGS DEBUG_FLAGS CC CXX LIB_FUZZING_ENGINE MAYHEM_JOBS COVERAGE_FLAGS

cd "$SRC"

# Generate configure (gitignored outputs; autoreconf is local, no network).
[ -x configure ] || ./autogen.sh

# 1) Sanitized, AFL-instrumented fuzz build. lsan_off.o and keep_crash_signals.o are linked into every
#    program via LIBS.
# -fno-sanitize=function: nvc's tree/type rewrite callbacks (object.c:692 object_rewrite calling
# simp_tree_local etc. through `object_t *(*)(object_t *, void *)`) are cast by design, which UBSan's
# function check rejects on the very first library bootstrap. ASan and the rest of UBSan stay halting.
FUZZ_FLAGS="$SANITIZER_FLAGS"
case "$FUZZ_FLAGS" in *undefined*) FUZZ_FLAGS="$FUZZ_FLAGS -fno-sanitize=function" ;; esac
mkdir -p build/fuzz
$CXX $FUZZ_FLAGS $DEBUG_FLAGS -c mayhem/lsan_off.cc -o build/lsan_off.o
$CC $DEBUG_FLAGS -O1 -c mayhem/keep_crash_signals.c -o build/keep_crash_signals.o
# AFL_LLVM_INSTRUMENT=CLASSIC: the default PCGUARD mode gives every edge its own map slot, and nvc has
# ~112k of them (AFL_DUMP_MAP_SIZE=112464), past the fixed 64k map Mayhem's AFL driver uses, so only the
# low guard IDs (shared startup code) were ever counted (~315 edges on every target). CLASSIC hashes
# edges into a fixed 64k map, so the whole program is measured. Checked after the build below.
export AFL_LLVM_INSTRUMENT=CLASSIC
(
  cd build/fuzz
  if [ ! -f config.status ]; then
    ../../configure --disable-llvm --disable-lto --without-bash-completion \
      CC="$AFL_CC" CXX="$AFL_CXX" \
      CFLAGS="-O1 $FUZZ_FLAGS $DEBUG_FLAGS" \
      CXXFLAGS="-O1 $FUZZ_FLAGS $DEBUG_FLAGS" \
      LDFLAGS="$FUZZ_FLAGS" LIBS="$SRC/build/lsan_off.o $SRC/build/keep_crash_signals.o"
  fi
  make -j"$MAYHEM_JOBS"
)
test -x build/fuzz/bin/nvc
# PCGUARD binaries print their map size and exit under AFL_DUMP_MAP_SIZE; a CLASSIC one just runs --version.
map_size=$(AFL_DUMP_MAP_SIZE=1 build/fuzz/bin/nvc --version 2>/dev/null | head -1)
case "$map_size" in *[!0-9]*|'') map_size=65536 ;; esac
[ "$map_size" -le 65536 ] || { echo "AFL map size $map_size > 65536 (Mayhem's map): stale PCGUARD objects? rm -rf build/fuzz" >&2; exit 1; }
unset AFL_LLVM_INSTRUMENT
test -d build/fuzz/lib/std

# 2) Normal-flags oracle build + unit tests.
mkdir -p build/test
(
  cd build/test
  if [ ! -f config.status ]; then
    env -u CFLAGS -u LDFLAGS ../../configure --disable-llvm --disable-lto --without-bash-completion \
      CC="$CC" CXX="$CXX" CFLAGS="-O2 -g $COVERAGE_FLAGS" LDFLAGS="$COVERAGE_FLAGS"
  fi
  make -j"$MAYHEM_JOBS"
  make -j"$MAYHEM_JOBS" bin/unit_test
)
test -x build/test/bin/unit_test
