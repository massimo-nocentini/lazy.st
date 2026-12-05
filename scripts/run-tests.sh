#!/bin/sh
# run-tests.sh - load Lazy into a copy of an image and run its tests
#
#   sh scripts/run-tests.sh <vm-dir> <image.zip | X.image>
#
# <vm-dir> holds the VM, pharo (the unzipped VM of a package, whose libraries
# are in lib/, build/vm of a native build, or node/ of make wasm, whose pharo
# runs pharo.js with node); <image> is a Pharo 12 to 15 image, zipped or not.
# The script works on a copy of the image in a directory of its own
# (LAZY_WORK_DIR, or a new one in TMPDIR): the .image and .changes are
# copied, the .sources next to them linked, and their pharo-local directory,
# when there is one, copied.  Then:
#
#   load   scripts/load.st loads the groups LAZY_GROUPS ('Core Tests' by
#          default) of BaselineOfLazy from this repository with Metacello,
#          with its checks (no undeclared variable; every extension method has
#          a selector that begins with lazy and replaced no method of the
#          image), and saves the image;
#   test   scripts/run-tests.st runs the test classes of every test package
#          that the load printed.
#
# The status is 0 when both steps passed.  HOME is the VM's business: set it
# to a scratch directory when the image must not read your preferences.
# Environment: LAZY_GROUPS, LAZY_WORK_DIR, LAZY_TIMEOUT (seconds a step may
# take, 1800 by default).

if test $# -ne 2; then
    echo "usage: $0 <vm-dir> <image.zip | X.image>" >&2
    exit 2
fi
VM_DIR=$(cd "$1" && pwd) || exit 2
IMAGE=$2
ST=$(cd "$(dirname "$0")/.." && pwd)
groups=${LAZY_GROUPS:-'Core Tests'}

if ! test -x "$VM_DIR/pharo"; then
    echo "FAIL: no $VM_DIR/pharo" >&2
    exit 1
fi
WORK=${LAZY_WORK_DIR:-$(mktemp -d "${TMPDIR:-/tmp}/lazy-tests.XXXXXX")} || exit 1
mkdir -p "$WORK" || exit 1
WORK=$(cd "$WORK" && pwd)
case $IMAGE in
*.zip)
    mkdir -p "$WORK/zip" && unzip -q -o "$IMAGE" -d "$WORK/zip" || exit 1
    image=$(ls "$WORK"/zip/*.image | head -1)
    ;;
*.image)
    image=$(cd "$(dirname "$IMAGE")" && pwd)/$(basename "$IMAGE")
    ;;
*)
    echo "FAIL: $IMAGE is neither a .zip nor a .image" >&2
    exit 1
    ;;
esac
if ! test -f "$image"; then
    echo "FAIL: no image in $IMAGE" >&2
    exit 1
fi
from=$(dirname "$image")
cp "$image" "$WORK/Lazy.image" || exit 1
changes=${image%.image}.changes
if test -f "$changes"; then cp "$changes" "$WORK/Lazy.changes"; else : >"$WORK/Lazy.changes"; fi
for sources in "$from"/*.sources; do
    if test -f "$sources"; then ln -sf "$sources" "$WORK/$(basename "$sources")"; fi
done
if test -d "$from/pharo-local" && ! test -d "$WORK/pharo-local"; then
    cp -R "$from/pharo-local" "$WORK/pharo-local" || exit 1
fi
rm -rf "$WORK/zip" "$WORK/PharoDebug.log"
echo "image: $image, copied to $WORK/Lazy.image"
echo "vm: $VM_DIR/pharo"

limit=
if command -v timeout >/dev/null 2>&1; then limit="timeout ${LAZY_TIMEOUT:-1800}"; fi
libs=$VM_DIR
if test -d "$VM_DIR/lib"; then libs=$VM_DIR/lib:$VM_DIR; fi
pharo() {
    (cd "$WORK" && LD_LIBRARY_PATH="$libs${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
	$limit "$VM_DIR/pharo" --headless Lazy.image --no-default-preferences "$@")
}

failed=0
(LAZY_ST_DIR=$ST LAZY_GROUPS=$groups; export LAZY_ST_DIR LAZY_GROUPS
 pharo st --save --quit "$ST/scripts/load.st") >"$WORK/load.out" 2>&1
status=$?
tr '\r' '\n' <"$WORK/load.out" | grep -v '^MetacelloNotification' | grep -v '^ *$' | sed 's/^/    /'
if test $status -ne 0 || ! grep -q '^Lazy: loaded, ' "$WORK/load.out"; then
    echo "FAIL load: $groups (exit status $status, see $WORK)"
    exit 1
fi
echo "load: $groups ($(git -C "$ST" log -1 --format=%h 2>/dev/null || echo 'lazy.st'))"

packages=$(tr '\r' '\n' <"$WORK/load.out" | sed -n 's/^Lazy: test packages//p' | head -1)
if test -z "$packages"; then
    echo "test: the groups $groups load no test package"
else
    (LAZY_TEST_PACKAGES=$(echo $packages); export LAZY_TEST_PACKAGES
     pharo st --quit "$ST/scripts/run-tests.st") >"$WORK/test.out" 2>&1
    status=$?
    tr '\r' '\n' <"$WORK/test.out" | grep -v '^ *$' | sed 's/^/    /'
    if test $status -ne 0 || ! grep -q '^Lazy tests: PASS' "$WORK/test.out"; then
	echo "FAIL test: $packages (exit status $status)"
	failed=1
    fi
fi
if test $failed = 0; then
    echo "PASS: $VM_DIR/pharo ($WORK)"
fi
exit $failed
