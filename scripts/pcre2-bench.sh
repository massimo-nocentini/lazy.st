#!/bin/sh
# pcre2-bench.sh - load Lazy and LazyPCRE2Benchmark into a copy of an image and run it
#
#   sh scripts/pcre2-bench.sh <vm-dir> <image.zip | X.image>
#
# <vm-dir> and <image> as for run-tests.sh (a native VM directory, or the
# node/ directory of a WebAssembly build); the image must have pcre2.st with
# PCRE2MatchCursor, and the VM the PCRE2Plugin.  The groups Core, PCRE2 and
# PCRE2Benchmarks are loaded by run-tests.sh (scripts/load.st, with its
# checks; Lazy-PCRE2-Tests runs too) into LAZY_WORK_DIR (a new directory in
# TMPDIR by default), then scripts/pcre2-bench.st runs pinned with taskset to
# the core LAZY_CORE (41 by default: pick an idle core whose hyperthread
# sibling is idle too; LAZY_CORE= runs unpinned).  LAZY_COUNT, LAZY_REPS and
# LAZY_REPEAT go to pcre2-bench.st.  It prints the lines of
# LazyPCRE2Benchmark>>runOn: (see its class comment); the status is 0 when
# the last line says 'LAZY B7: ... PASS'.  HOME is the VM's business: set it
# to a scratch directory.

if test $# -ne 2; then
    echo "usage: $0 <vm-dir> <image.zip | X.image>" >&2
    exit 2
fi
VM_DIR=$(cd "$1" && pwd) || exit 2
ST=$(cd "$(dirname "$0")/.." && pwd)
WORK=${LAZY_WORK_DIR:-$(mktemp -d "${TMPDIR:-/tmp}/lazy-pcre2.XXXXXX")} || exit 1
mkdir -p "$WORK" || exit 1
WORK=$(cd "$WORK" && pwd)
core=${LAZY_CORE-41}

LAZY_GROUPS='Core PCRE2 PCRE2Benchmarks' LAZY_WORK_DIR=$WORK sh "$ST/scripts/run-tests.sh" "$VM_DIR" "$2" >"$WORK/bench-load.out" 2>&1
if ! grep -q '^PASS' "$WORK/bench-load.out"; then
    cat "$WORK/bench-load.out"
    echo "FAIL: loading Core PCRE2 PCRE2Benchmarks (see $WORK)"
    exit 1
fi
pin=
if test -n "$core"; then pin="taskset -c $core"; fi
libs=$VM_DIR
if test -d "$VM_DIR/lib"; then libs=$VM_DIR/lib:$VM_DIR; fi
(cd "$WORK" && LD_LIBRARY_PATH="$libs${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
    $pin "$VM_DIR/pharo" --headless Lazy.image --no-default-preferences st "$ST/scripts/pcre2-bench.st") >"$WORK/bench.out" 2>&1
status=$?
tr '\r' '\n' <"$WORK/bench.out" | grep -v '^ *$'
if test $status -ne 0 || ! grep -q 'LAZY B7: ' "$WORK/bench.out"; then
    echo "FAIL: pcre2-bench (exit status $status, see $WORK)"
    exit 1
fi
tr '\r' '\n' <"$WORK/bench.out" | grep -q '^LAZY B7: .*: PASS$'
