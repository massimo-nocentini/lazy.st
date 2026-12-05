#!/bin/sh
# eager-regression.sh - does loading lazy.st make Pharo's eager operations slower?
#
#   sh scripts/eager-regression.sh <vm-dir> <image>
#
# Why layouts.  On the Cog VM the time of an eager operation depends on the
# heap layout of the image it runs in: copies of one image that differ only
# by a class of 1, 10 or 40 trivial methods (no lazy.st) differ from the
# untouched image by up to 10-20 % on single cells and by 2-5 % in geometric
# mean (Pharo 15, measured when this script was written), because any change
# moves the objects that the method caches and the inline caches hash; and a
# Metacello load leaves its own residue (select: on an OrderedCollection of a
# million elements was 6 % slower after loading a dummy package).  One image
# with lazy.st against one without would measure that luck, not lazy.st.  So
# the script compares layouts in pairs that differ only by what was loaded:
#
#   before-M  the image, plus a dummy package (BaselineOfZzLayoutProbe: one
#             class of 60 methods, written into the work directory) loaded
#             with Metacello, plus a class ZzLayoutProbe of M trivial methods
#             (none for M = 0), saved;
#   after-M   the image, plus the groups EAGER_GROUPS of BaselineOfLazy
#             ('Core' by default) loaded by scripts/load.st, plus the same
#             class of M methods, saved;
#
# for each M of EAGER_LAYOUTS ('0 1 10' by default), in a directory of their
# own (EAGER_WORK_DIR, or a new one in TMPDIR; images already there are
# reused as they are).  Then scripts/eager-regression.st times the eager
# operations on every image, EAGER_ROUNDS times (2 by default), in a rotating
# order, pinned with taskset to the core EAGER_CORE (45 by default: pick an
# idle one whose hyperthread sibling is idle too; EAGER_CORE= runs unpinned).
# The time of a cell in an image is its best over every sample of every round
# (a cell whose first sample takes more than EAGER_SLOW seconds takes one
# sample a round: see eager-regression.st).  It prints the table
#
#   operation class size best-bef worst-bef best-aft worst-aft aft/bef verdict
#
# in nanoseconds per element, where aft/bef is best-after / best-before and
# verdict is best-after / worst-before, with a '<' when it is above
# EAGER_LIMIT (1.02): the best layout with lazy.st is slower than the slowest
# layout without it.  Then, for each M, the geometric mean of after-M /
# before-M over the cells, the EAGER_CELLS value that reruns the marked
# cells, and
#
#   eager: <n> cells, <m> marked, worst <verdict> (<cell>), geomean after/before <g>: PASS|FAIL
#
# where g is the geometric mean over every cell of best-after / best-before.
# The verdict and the status (1 on FAIL) are those of g against EAGER_LIMIT;
# the marks are for a rerun, not a verdict: on this host (an x86_64 server
# with other users) the same image measured in two sessions an hour apart
# moved by 2 % in geometric mean and by -22 % to +28 % on single cells, and
# twelve images without lazy.st measured in one session spread from 9.6 to
# 13.0 ns per element on do: over an Array of 1000, so a single cell cannot
# show 2 %.  Rerun the marked cells only, with more
# rounds, in the same directory:
#
#   EAGER_CELLS='collect: Set 1000 |do: Array 10 ' EAGER_ROUNDS=4 \
#   EAGER_WORK_DIR=<the same directory> sh scripts/eager-regression.sh ...
#
# EAGER_REPORT=1 prints the report of the cells.txt of EAGER_WORK_DIR again,
# without measuring.
#
# Time: about 4.5 min per image and round on a 2026 x86_64 core, most of it
# in the five cells of a Set and a Dictionary of a million elements that take
# 30-70 s each in Pharo's own select:/reject:/collect: (EAGER_EXCLUDE leaves
# cells out).  HOME is the VM's business: set it to a scratch directory.
# Linux (taskset).

if test $# -ne 2; then
    echo "usage: $0 <vm-dir> <image>" >&2
    exit 2
fi
VM_DIR=$(cd "$1" && pwd) || exit 2
IMAGE=$(cd "$(dirname "$2")" && pwd)/$(basename "$2")
ST=$(cd "$(dirname "$0")/.." && pwd)
rounds=${EAGER_ROUNDS:-2}
core=${EAGER_CORE-45}
limit=${EAGER_LIMIT:-1.02}
layouts=${EAGER_LAYOUTS:-'0 1 10'}
WORK=${EAGER_WORK_DIR:-$(mktemp -d "${TMPDIR:-/tmp}/lazy-eager.XXXXXX")} || exit 1
mkdir -p "$WORK" || exit 1
WORK=$(cd "$WORK" && pwd)
libs=$VM_DIR
if test -d "$VM_DIR/lib"; then libs=$VM_DIR/lib:$VM_DIR; fi
pin=
if test -n "$core"; then pin="taskset -c $core"; fi
pharo() { # dir args...
    dir=$1; shift
    (cd "$WORK/$dir" && LD_LIBRARY_PATH="$libs${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
	$pin "$VM_DIR/pharo" --headless Eager.image --no-default-preferences "$@")
}

images=
for m in $layouts; do images="$images before-$m after-$m"; done

report() {
awk -v limit="$limit" -v layouts="$layouts" '
    { key = $2 " " $3 " " $4; t = $5 + 0
      if (!(key in seen)) { seen[key] = 1; order[++n] = key }
      k = $1 SUBSEP key; if (!(k in best) || t < best[k]) best[k] = t }
    END {
      nl = split(layouts, L, " ")
      printf "%-15s %-17s %7s %9s %9s %9s %9s %7s %7s\n", "operation", "class", "size", "best-bef", "worst-bef", "best-aft", "worst-aft", "aft/bef", "verdict"
      worst = 0; above = 0; g = 0; rerun = ""
      for (i = 1; i <= n; i++) {
        k = order[i]; split(k, f, " ")
        bb = 1e30; wb = 0; ba = 1e30; wa = 0
        for (j = 1; j <= nl; j++) {
          v = best["before-" L[j] SUBSEP k]; if (v < bb) bb = v; if (v > wb) wb = v
          v = best["after-" L[j] SUBSEP k]; if (v < ba) ba = v; if (v > wa) wa = v
          pg[j] += log(best["after-" L[j] SUBSEP k] / best["before-" L[j] SUBSEP k]) }
        r = ba / wb; g += log(ba / bb)
        flag = ""
        if (r > limit) { above++; flag = " <"; rerun = rerun (rerun == "" ? "" : "|") k " " }
        if (r > worst) { worst = r; worstKey = k }
        printf "%-15s %-17s %7s %9.3f %9.3f %9.3f %9.3f %7.3f %7.3f%s\n", f[1], f[2], f[3], bb, wb, ba, wa, ba / bb, r, flag
      }
      for (j = 1; j <= nl; j++) printf "layout %s: geomean after/before %.4f\n", L[j], exp(pg[j] / n)
      if (rerun != "") printf "rerun: EAGER_CELLS=\x27%s\x27\n", rerun
      printf "eager: %d cells, %d marked, worst %.3f (%s), geomean after/before %.4f: %s\n", n, above, worst, worstKey, exp(g / n), (exp(g / n) > limit ? "FAIL" : "PASS")
      exit (exp(g / n) > limit) }' "$WORK/cells.txt"
}
if test -n "${EAGER_REPORT:-}"; then
    report
    exit $?
fi

# the dummy package of the before images
dummy=$WORK/zz-probe/src
if ! test -f "$dummy/ZzLayoutProbePackage/ZzLayoutProbeThing.class.st"; then
    mkdir -p "$dummy/BaselineOfZzLayoutProbe" "$dummy/ZzLayoutProbePackage" || exit 1
    printf '{\n\t#format : #tonel\n}\n' >"$dummy/.properties"
    printf "Package { #name : 'BaselineOfZzLayoutProbe' }\n" >"$dummy/BaselineOfZzLayoutProbe/package.st"
    printf "Class {\n\t#name : 'BaselineOfZzLayoutProbe',\n\t#superclass : 'BaselineOf',\n\t#category : 'BaselineOfZzLayoutProbe',\n\t#package : 'BaselineOfZzLayoutProbe'\n}\n\n{ #category : 'baselines' }\nBaselineOfZzLayoutProbe >> baseline: spec [\n\t<baseline>\n\tspec for: #common do: [\n\t\tspec package: 'ZzLayoutProbePackage'.\n\t\tspec group: 'Core' with: #( 'ZzLayoutProbePackage' ) ]\n]\n" \
	>"$dummy/BaselineOfZzLayoutProbe/BaselineOfZzLayoutProbe.class.st"
    printf "Package { #name : 'ZzLayoutProbePackage' }\n" >"$dummy/ZzLayoutProbePackage/package.st"
    {
	printf "Class {\n\t#name : 'ZzLayoutProbeThing',\n\t#superclass : 'Object',\n\t#instVars : [ 'a', 'b' ],\n\t#category : 'ZzLayoutProbePackage',\n\t#package : 'ZzLayoutProbePackage'\n}\n"
	i=1
	while test $i -le 60; do
	    printf "\n{ #category : 'probe' }\nZzLayoutProbeThing >> zz%d [\n\n\t^ a ifNil: [ %d ] ifNotNil: [ :x | x + b ]\n]\n" $i $i
	    i=$((i + 1))
	done
    } >"$dummy/ZzLayoutProbePackage/ZzLayoutProbeThing.class.st"
fi
cat >"$WORK/zz-probe.st" <<EOF
"load the dummy package of the before images"
[ Metacello new baseline: 'ZzLayoutProbe'; repository: 'tonel://$dummy'; load: #( 'Core' ) ]
	on: Warning do: [ :warning | warning resume ].
Stdio stdout nextPutAll: 'zz-probe ' , (Smalltalk at: #ZzLayoutProbeThing) selectors size printString; lf; flush.
EOF
for dir in $images; do
    test -f "$WORK/$dir/Eager.image" && continue
    m=${dir#*-}
    mkdir -p "$WORK/$dir" || exit 1
    cp "$IMAGE" "$WORK/$dir/Eager.image" || exit 1
    if test -f "${IMAGE%.image}.changes"; then cp "${IMAGE%.image}.changes" "$WORK/$dir/Eager.changes"; else : >"$WORK/$dir/Eager.changes"; fi
    for sources in "$(dirname "$IMAGE")"/*.sources; do
	if test -f "$sources"; then ln -sf "$sources" "$WORK/$dir/$(basename "$sources")"; fi
    done
    case $dir in
    before-*)
	pharo "$dir" st --save --quit "$WORK/zz-probe.st" >"$WORK/$dir.load" 2>&1
	if ! tr '\r' '\n' <"$WORK/$dir.load" | grep -q '^zz-probe 60$'; then
	    echo "FAIL: loading the dummy package into $dir (see $WORK/$dir.load)" >&2
	    rm -f "$WORK/$dir/Eager.image"
	    exit 1
	fi ;;
    after-*)
	(LAZY_ST_DIR=$ST LAZY_GROUPS=${EAGER_GROUPS:-Core}; export LAZY_ST_DIR LAZY_GROUPS
	 pharo "$dir" st --save --quit "$ST/scripts/load.st") >"$WORK/$dir.load" 2>&1
	if ! grep -q '^Lazy: loaded, ' "$WORK/$dir.load"; then
	    echo "FAIL: loading lazy.st into $dir (see $WORK/$dir.load)" >&2
	    rm -f "$WORK/$dir/Eager.image"
	    exit 1
	fi ;;
    esac
    # the probe class (M = 0: a save with nothing more)
    {
	echo '"the layout probe: a class of trivial methods, or nothing"'
	if test "$m" -gt 0; then
	    echo "| class | class := (Object << #ZzLayoutProbe) package: 'ZzLayoutProbe'; install."
	    echo "1 to: $m do: [ :i | class compile: 'zz' , i printString , ' ^ ' , i printString classified: 'probe' ]."
	    echo "Stdio stdout nextPutAll: 'probe ' , class selectors size printString; lf; flush."
	else
	    echo "Stdio stdout nextPutAll: 'probe 0'; lf; flush."
	fi
    } >"$WORK/probe-$m.st"
    pharo "$dir" st --save --quit "$WORK/probe-$m.st" >"$WORK/$dir.probe" 2>&1
    if ! tr '\r' '\n' <"$WORK/$dir.probe" | grep -q "^probe $m\$"; then
	echo "FAIL: the probe class of $dir (see $WORK/$dir.probe)" >&2
	rm -f "$WORK/$dir/Eager.image"
	exit 1
    fi
done
echo "image: $IMAGE"
first=$(echo $layouts | awk '{ print $1 }')
echo "vm: $VM_DIR/pharo, core ${core:-none}, $rounds rounds, layouts $layouts, $(git -C "$ST" log -1 --format=%h 2>/dev/null || echo 'lazy.st') $(tr '\r' '\n' <"$WORK/after-$first.load" 2>/dev/null | grep '^Lazy: loaded, ')"

: >"$WORK/cells.txt"
round=1
while test $round -le "$rounds"; do
    # (a rotating order: round r starts 3 (r - 1) images further)
    order=$(echo $images | awk -v r=$round '{ for (i = 0; i < NF; i++) printf "%s ", $(((i + (r - 1) * 3) % NF) + 1) }')
    for dir in $order; do
	pharo "$dir" st --quit "$ST/scripts/eager-regression.st" >"$WORK/$dir-$round.out" 2>&1
	if ! grep -q '^eager: done' "$WORK/$dir-$round.out"; then
	    echo "FAIL: $dir round $round (see $WORK/$dir-$round.out)" >&2
	    exit 1
	fi
	tr '\r' '\n' <"$WORK/$dir-$round.out" | sed -n "s/^cell /$dir /p" >>"$WORK/cells.txt"
    done
    round=$((round + 1))
done

report
