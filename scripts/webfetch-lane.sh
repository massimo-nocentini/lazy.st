#!/bin/sh
# webfetch-lane.sh - Lazy-WebFetch on the WebAssembly VM of node, against the
# server of the lane 81 of the VM
#
#   sh scripts/webfetch-lane.sh <wasm-dir> <image.zip | X.image> <pharo-vm>
#
# <wasm-dir> is a WebAssembly build directory of pharo-vm (make wasm: its
# node/pharo, and config.make, whose NODE runs it unless NODE is set), with the
# WebFetch plugin and the FFI; <image> a Pharo 12 to 15 image with the groups
# Core and Tests of web-fetch.st (the batteries image has them); <pharo-vm> a
# checkout of pharo-vm, whose tests/wasm/lib/fetch-http.mjs is the server of
# its lane 81 (tests/wasm/lanes/81-webfetch.sh).  In the work directory
# (LAZY_WORK_DIR, or a new one in TMPDIR):
#
#   server    node fetch-http.mjs; its URL goes into WEB_FETCH_SERVER and into
#             the file webfetch.lane of the work directory, which the scripts
#             read when the VM has no environment;
#   suite     scripts/run-tests.sh <wasm-dir>/node <image> with LAZY_GROUPS
#             'Core Tests WebFetch': loads them, and runs Lazy-Tests and
#             Lazy-WebFetch-Tests, whose live tests (LazyWebFetchLiveTest) go to
#             the server: every test passes, and none is skipped;
#   callback  scripts/webfetch-callback.st in the loaded image: lazyChunks and
#             lazyLines while a real FFI callback runs ('lazy callback: N of N');
#   stats     what the server saw (its /_stats): the requests, and how many
#             the client closed before their end (take: 3, the aborted calls).
#
# It prints 'PASS' or 'FAIL <step>' per step and exits with 1 when one failed.
# Environment: NODE, LAZY_WORK_DIR, LAZY_TIMEOUT (seconds a step may take,
# 1800 by default).

if test $# -ne 3; then
    echo "usage: $0 <wasm-dir> <image.zip | X.image> <pharo-vm>" >&2
    exit 2
fi
WASM_DIR=$(cd "$1" && pwd) || exit 2
IMAGE=$2
PV=$(cd "$3" && pwd) || exit 2
ST=$(cd "$(dirname "$0")/.." && pwd)
SERVER_JS=$PV/tests/wasm/lib/fetch-http.mjs
if ! test -x "$WASM_DIR/node/pharo" || ! test -f "$SERVER_JS"; then
    echo "FAIL: no $WASM_DIR/node/pharo or no $SERVER_JS" >&2
    exit 1
fi
if test -z "${NODE:-}" && test -f "$WASM_DIR/config.make"; then
    NODE=$(sed -n 's/^NODE = //p' "$WASM_DIR/config.make")
fi
NODE=${NODE:-node}
export NODE
WORK=${LAZY_WORK_DIR:-$(mktemp -d "${TMPDIR:-/tmp}/lazy-webfetch.XXXXXX")} || exit 1
mkdir -p "$WORK" || exit 1
WORK=$(cd "$WORK" && pwd)
limit=
if command -v timeout >/dev/null 2>&1; then limit="timeout ${LAZY_TIMEOUT:-1800}"; fi

# server
"$NODE" "$SERVER_JS" >"$WORK/server.url" 2>"$WORK/server.err" &
server=$!
trap 'kill $server 2>/dev/null' EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM
n=0
while ! test -s "$WORK/server.url" && test $n -lt 100; do n=$((n + 1)); sleep 0.1; done
url=$(head -n 1 "$WORK/server.url")
if test -z "$url"; then
    echo "FAIL server: $(cat "$WORK/server.err")"
    exit 1
fi
echo "$url" >"$WORK/webfetch.lane"
WEB_FETCH_SERVER=$url
export WEB_FETCH_SERVER
echo "server: $url ($("$NODE" --version))"

failed=0
# suite
LAZY_GROUPS='Core Tests WebFetch' LAZY_WORK_DIR=$WORK sh "$ST/scripts/run-tests.sh" "$WASM_DIR/node" "$IMAGE" >"$WORK/suite.out" 2>&1
status=$?
cat "$WORK/suite.out"
skipped=$(tr '\r' '\n' <"$WORK/test.out" 2>/dev/null | grep -c '^skipped ')
live=$(tr '\r' '\n' <"$WORK/test.out" 2>/dev/null | grep -c '^Lazy-WebFetch-Tests: ')
if test $status -ne 0 || test "$live" -ne 1; then
    echo "FAIL suite (exit status $status)"
    failed=1
elif test "$skipped" -ne 0; then
    echo "FAIL suite: $skipped tests skipped"
    failed=1
else
    echo "PASS suite"
fi

# callback
if test -f "$WORK/Lazy.image"; then
    (cd "$WORK" && $limit "$WASM_DIR/node/pharo" --headless Lazy.image --no-default-preferences st --quit "$ST/scripts/webfetch-callback.st") >"$WORK/callback.out" 2>&1
    status=$?
    out=$(tr '\r' '\n' <"$WORK/callback.out" | grep -v '^ *$')
    echo "$out" | sed 's/^/    /'
    last=$(echo "$out" | grep '^lazy callback: ' | tail -n 1)
    all=${last#lazy callback: }
    all=${all%% of *}
    if test $status -ne 0 || test -z "$last" || test "x$last" != "xlazy callback: $all of $all"; then
	echo "FAIL callback (exit status $status)"
	failed=1
    else
	echo "PASS callback: $all of $all"
    fi
fi

# stats
echo "server: $("$NODE" -e 'fetch(process.argv[1] + "/_stats").then(r => r.json()).then(s => console.log(s.requests.length + " requests, " + s.closed + " closed by the client before their end"))' "$url" 2>&1)"
if test $failed = 0; then
    echo "PASS: $WASM_DIR/node/pharo ($WORK)"
fi
exit $failed
