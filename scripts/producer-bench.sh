#!/bin/sh
# producer-bench.sh - load Lazy and LazyProducerBenchmark into a copy of an image and run the gate G-L
#
#   sh scripts/producer-bench.sh <vm-dir> <image.zip | X.image>
#
# <vm-dir> and <image> as for run-tests.sh (a native VM directory, or the
# node/ directory of a WebAssembly build); the image must have sqlite.st and
# simdcsv.st with their batch source protocol (SQLiteCursor>>nextBatch, the
# public SimdCSVReader>>nextBatch), as the batteries image does, and the VM
# their plugins (or SimdCSV's Smalltalk backend).  The groups Core and
# ProducerBenchmarks are loaded by run-tests.sh (scripts/load.st, with its
# checks) into LAZY_WORK_DIR (a new directory in TMPDIR by default), then
# scripts/producer-bench.st runs pinned with taskset to the core LAZY_CORE
# (41 by default: pick an idle core whose hyperthread sibling is idle too;
# LAZY_CORE= runs unpinned).  LAZY_DATA (the databases, made when missing:
# LAZY_WORK_DIR by default), LAZY_ROWS, LAZY_REPS, LAZY_REPEAT and LAZY_PARTS
# go to producer-bench.st.  It prints the lines of LazyProducerBenchmark>>runOn:
# (see its class comment); the status is 0 when the last line says
# 'LAZY GATE: ... PASS'.  HOME is the VM's business: set it to a scratch
# directory.

if test $# -ne 2; then
    echo "usage: $0 <vm-dir> <image.zip | X.image>" >&2
    exit 2
fi
VM_DIR=$(cd "$1" && pwd) || exit 2
ST=$(cd "$(dirname "$0")/.." && pwd)
WORK=${LAZY_WORK_DIR:-$(mktemp -d "${TMPDIR:-/tmp}/lazy-gate.XXXXXX")} || exit 1
mkdir -p "$WORK" || exit 1
WORK=$(cd "$WORK" && pwd)
core=${LAZY_CORE-41}
data=${LAZY_DATA:-$WORK}
mkdir -p "$data" || exit 1
data=$(cd "$data" && pwd)

LAZY_GROUPS='Core ProducerBenchmarks' LAZY_WORK_DIR=$WORK sh "$ST/scripts/run-tests.sh" "$VM_DIR" "$2" >"$WORK/gate-load.out" 2>&1
if ! grep -q '^PASS' "$WORK/gate-load.out"; then
    cat "$WORK/gate-load.out"
    echo "FAIL: loading Core ProducerBenchmarks (see $WORK)"
    exit 1
fi
pin=
if test -n "$core"; then pin="taskset -c $core"; fi
libs=$VM_DIR
if test -d "$VM_DIR/lib"; then libs=$VM_DIR/lib:$VM_DIR; fi
(cd "$WORK" && LAZY_DATA=$data LD_LIBRARY_PATH="$libs${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
    $pin "$VM_DIR/pharo" --headless Lazy.image --no-default-preferences st "$ST/scripts/producer-bench.st") >"$WORK/gate.out" 2>&1
status=$?
tr '\r' '\n' <"$WORK/gate.out" | grep -v '^ *$'
if test $status -ne 0 || ! grep -q 'LAZY GATE: ' "$WORK/gate.out"; then
    echo "FAIL: producer-bench (exit status $status, see $WORK)"
    exit 1
fi
tr '\r' '\n' <"$WORK/gate.out" | grep -q '^LAZY GATE: .*: PASS$'
