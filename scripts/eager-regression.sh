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
#   before-M  the image, plus a class ZzLayoutProbe of M trivial methods
#             and a global ByteArray of M x 4,099 bytes (none for M = 0, so
#             that the layouts differ by sizes that are not multiples of a
#             cache line or a page), plus a dummy package (BaselineOfZzLayoutProbe:
#             one class of 60 methods, written into the work directory) loaded
#             with Metacello, saved;
#   after-M   the image, plus the same class and ByteArray, plus the groups
#             EAGER_GROUPS of BaselineOfLazy ('Core' by default) loaded by
#             scripts/load.st, plus the file EAGER_AFTER_ST when it is set
#             (see below), saved;
#
# The probe class comes first, so that what is loaded after it lands at
# other places in each layout.  With the probe class last (as this script
# had it), every after-M held lazy.st's objects at the same places and so
# shared their luck: run on identical code from five work directories, 4 of
# 5 runs failed, each on 1-2 cells of its own that every layout pair and
# every confirming round of the run showed slower (with:collect: over a
# ByteString of a million elements 1.12-1.14, detect:ifNone: over an Array
# of 10 1.08-1.12), and that a run of the same images with 16 rounds in 16
# places found within 1 %.  A slowdown of an operation shows in every
# layout; the luck of where an object lands now differs between them.
#
# for each M of EAGER_LAYOUTS ('0 1 10' by default), in the work directory
# EAGER_WORK_DIR (or a new one in TMPDIR), as img/before-M/Eager.image and
# img/after-M/Eager.image; images already there are reused as they are.
#
# Why one place.  Where an image runs moves its eager timings too: the same
# image, byte for byte, ran do: over an Array of a million elements at
# 12.3 ns per element in the directory it had been built and measured in
# and at 9.4 ns in a new directory beside it with a name of the same length,
# run after run; in that second directory, after one run had left its
# pharo-local there, at 10.2 (Pharo 15 batteries, Cog; directories named
# after the images made every after-M look slower than its before-M).  The
# path of the image, the working directory and what earlier runs left in it
# (pharo-local, Epicea's ombu-sessions) all reach the heap at start-up.  So
# every image is built in one directory (WORK/build, emptied before each
# build) and is measured in one directory per round, WORK/run-<2 to 32 hex
# digits> with a new random name (and length) each round, emptied and given a
# fresh copy of the image (Eager.image, Eager.changes, the .sources links)
# before each run: in a round every image runs from the same path in the same
# state, and the rounds sample several places, which every image shares (with
# names of one length, a run's places all favoured one image: select: over an
# OrderedCollection of 10 took 31.0-31.4 ns per element in every before-M and
# 31.8-32.3 in every after-M through six rounds of one run, 32.0-32.5 in both
# in the runs from other directories).
#
# Why each cell on its own.  Where the JIT puts the methods a cell runs, and
# which classes the send sites of do:, at: and value: saw in the cells
# before, move the time of a cell by up to 25 % between two saves of one
# image, the same way run after run: the slowest of the three before layouts
# was 7.7 % slower than the fastest in geometric mean over the cells, and
# more than 5 % on 90 of 145 cells (Pharo 15, Cog), so it hid a 5 %
# regression, while one lucky layout marked cells that no rerun cleared.  So
# scripts/eager-regression.st runs at priority timingPriority - 1 and throws
# away all machine code before each cell (see its comment; EAGER_ISOLATE=0
# measures the old way): the same three images then spread by 2.2 %, more
# than 5 % on 16 cells.
#
# Why a new order of the cells each round.  Even so, a cell can take one of
# two or three times on an image, the same way run after run, and another
# on an image that differs only by what was loaded: collect: over an Array
# of 10 took 13.9, 15.6, 16.5 or 17.3 ns per element (Pharo 15 batteries,
# Cog) depending on the image, on the text of eager-regression.st (a
# throwaway warm-up moved before-0 from 13.9 to 16.9 and after-0 from 16.5
# to 14.7) and on the path the image ran from (a before-0 at 13.88 ns in
# run-9f8e7d6c took 17.35 in run-0a1b2c3d).  Throwing away the machine code
# does not change it: what the cells before it allocated and left in the
# heap does.  With one fixed order, the first cell (collect: Array 10) marked
# itself at 1.13 in every layout pair of a run, and another run of the same
# images, from other places, cleared it.  So each round draws a new order of
# the cells (EAGER_SEED, printed with the round, given to every image of the
# round; EAGER_SHUFFLE=0 keeps the order of the table below), each cell makes
# its own collection, a throwaway sample of a small cell runs before the
# first one measured, and before each sample a ByteArray of a random size
# (0-64 KiB, in old space for a million elements) moves what the sample
# allocates (EAGER_SHIFT=0 leaves it out): with:collect: over an Array of a
# million elements took 16.5, 17.0, 18.3 or 20.0 ns per element depending
# only on such a ByteArray before it, in the image without lazy.st as in the
# one with it.  A cell's best sample then comes from several states of the
# heap, as many for an image with lazy.st as for one without.  A cell of
# a million elements runs one sample first, thrown away, and a full garbage
# collection before every sample, so that it measures old space that was
# used already, whatever ran before it, and every sample alike (the padding
# of the sample before it is freed): first: over an OrderedCollection of a
# million elements took 3.0 ns per element when it ran alone (a rerun of a
# marked cell) and 1.2 after other cells, so a rerun could never clear such
# a mark.
#
# scripts/eager-regression.st times the eager operations on every image,
# EAGER_ROUNDS times (2 by default; 0 builds the images and stops), pinned
# with taskset to the core EAGER_CORE (45 by default: pick an idle one whose
# hyperthread sibling is idle too; EAGER_CORE= runs unpinned).  The order of
# the images: round n starts 2 (n - 1) images further (a whole layout pair
# at a time) and is reversed when n is even, so that in every layout
# before-M runs just before after-M in one round and just after it in the
# next (with a rotation of 3 images, layouts 0 and 10 always ran before-M
# first).  The rounds of the rerun go on with the same numbering.  The time
# of a cell in an image is its best over every sample of every round.  A
# cell takes one sample a round (a full garbage collection, then the
# sample) when the first run (round 1's first image, before-M) found its
# first sample above EAGER_SLOW seconds: every later run of every image
# samples that cell, and only it, that way, so that both sides of a pair
# sample a cell alike (deciding by each image's own time measured a cell
# within a few % of the threshold by a single sample in one image and by
# the best of 5 in another: -9 % to +20 %; see eager-regression.st).  It
# prints the table
#
#   operation class size best-bef worst-bef best-aft worst-aft aft/bef paired pairs
#
# in nanoseconds per element, where aft/bef is best-after / best-before over
# all the samples, paired the median over the rounds and layouts of
# after-M / before-M in one round (the best sample of each image in that
# round), and pairs the number of layouts M whose median of after-M /
# before-M over the rounds is above half the limit (1.01).  A slowdown of
# one operation shows in each pair of images that differ only by what was
# loaded, in every round, while the luck of a layout moves one pair, not all
# of them the same way (on the samples of two runs of 150 cells, Pharo 15
# batteries on Cog, a pair threshold of 1.00 marked 5 cells of each, 1.01
# one), and the luck of a round moves the images of one round: in one round
# of six, allSatisfy: over an OrderedCollection of 10 took 17.5-18.1 ns per
# element in every before-M and 20.3-20.4 in every after-M, 19.2-21.2 in
# both in the other five, so the best samples alone (as this script
# compared them) marked it at 1.10.  Comparing the best after with the
# slowest before instead (as it did earlier) let a slowdown smaller than the
# spread of the before layouts (5-30 % on some cells) pass unmarked.
# Samples carry their image and round (before-0@1, after-10@c2); a file of
# samples without rounds counts as one round.  Then, for each M, the
# geometric mean of best after-M / best before-M over the cells, the
# EAGER_CELLS value of the marked cells, and
#
#   eager: <n> cells, <m> marked, worst <aft/bef> (<cell>), geomean after/before <g>: PASS|FAIL
#
# where g is the geometric mean over every cell of best-after / best-before
# (the best samples of the first rounds; the rerun's only judge the
# candidates).  EAGER_REPORT=1 writes nothing into EAGER_WORK_DIR (a
# read-only one works).
#
# Marks.  Every cell whose paired median is above half the limit (1.01 for
# EAGER_LIMIT 1.02) after the first rounds is a candidate, whatever its pairs,
# and is rerun (a cell above EAGER_LIMIT shows '?' or '<' in that table; a
# gate at the limit itself let a planted 9 % slowdown, paired 1.011 over 2
# rounds, pass without a rerun); a cell is marked ('<') when its paired median is above
# EAGER_LIMIT and at least half of the layouts (rounded up: 2 of 3) are above
# half the limit.  (This script wanted every layout above it, and so let a
# cell 4 % slower in two layouts of three pass, as with:collect: over an
# Array of 1000 at 1.176 did, unmarked and not rerun.)  One session on this
# host (an x86_64 server with other users) cannot show 2 % on a single cell
# (the same image measured in two sessions an hour apart moved by 2 % in
# geometric mean and by -22 % to +28 % on single cells), so the candidates
# are rerun, EAGER_CONFIRM rounds more (4 by default) on every image, in the
# same order of images and each round in a new place, into confirm.txt,
# together with decoys: 2 cells for each candidate (at least 6) drawn at
# random among the others (not those that take one sample), so that a
# candidate never runs alone or among candidates only (a rerun of the marked
# cells alone put every after-M of with:collect: over a ByteString of a
# million elements at 15.9-18.4 ns and every before-M at 14.1-14.7, which the
# full rounds had equal).  The rerun's samples alone judge the candidates
# (the decoys are not judged): a candidate is marked when it is marked in
# them.  The final line decides, and the status is 1 on FAIL: FAIL when a
# cell is marked (a regression of one eager operation, however small its
# weight in g) or when g is above EAGER_LIMIT; PASS otherwise.
# EAGER_CONFIRM=0 skips the rerun: the marks of the first rounds then decide.
#
# What it covers: Pharo's own eager operations with lazy.st loaded (and
# whatever EAGER_AFTER_ST loads after it), not the producers' eager APIs
# (SQLite execute:/rowsOf:/cursors, SimdCSV's reader, PCRE2's searches,
# WebFetch's streams): a change to a producer is measured by its own A/B of
# those APIs before and after, in the message of the commit that makes it.
#
# Some cells only.  EAGER_CELLS (alternatives separated by |, each matched,
# from the start of a word, against '<operation> <class> <size> ') measures
# the cells it names, in the
# same directory (the images are reused), into chosen.txt and
# chosen-confirm.txt (cells.txt and confirm.txt, a whole run's, are kept):
#
#   EAGER_CELLS='collect: Set 1000 |do: Array 10 ' EAGER_ROUNDS=4 \
#   EAGER_WORK_DIR=<the same directory> sh scripts/eager-regression.sh ...
#
# Such a run decides on its marked cells only: cells chosen because they
# looked slow are no sample of the operations, so their geometric mean is
# printed but not judged ('not judged' in the final line).  EAGER_EXCLUDE
# (the same form) leaves cells out of every run, and the geometric mean of
# the others is judged.
#
# EAGER_AFTER_ST is a file of Smalltalk that every after-M image runs (st
# --save) after lazy.st (and after its probe class): a producer change to
# measure with lazy.st, or a planted slowdown to see the check fail.  It
# must print a line 'eager-after: ok' (the image is not kept otherwise).
#
# EAGER_REPORT=1 prints the final report of the samples in EAGER_WORK_DIR
# again (EAGER_CELLS set: of chosen.txt), without measuring.
# scripts/eager-regression-test.sh checks the report's verdicts on made-up
# timings.
#
# Time: about 4.5 min per image and round on a 2026 x86_64 core, most of it
# in the five cells of a Set and a Dictionary of a million elements that take
# 30-70 s each in Pharo's own select:/reject:/collect: (EAGER_EXCLUDE leaves
# cells out; a candidate among them costs EAGER_CONFIRM x 6 such samples
# more), plus a full garbage collection (about 0.1 s) before each of the 6
# samples of the other cells of a million elements, plus a copy of the image
# before each run.  HOME is the VM's
# business: set it to a scratch directory.  Linux (taskset).

if test $# -ne 2; then
    echo "usage: $0 <vm-dir> <image>" >&2
    exit 2
fi
VM_DIR=$(cd "$1" && pwd) || exit 2
IMAGE=$(cd "$(dirname "$2")" && pwd)/$(basename "$2")
ST=$(cd "$(dirname "$0")/.." && pwd)
rounds=${EAGER_ROUNDS:-2}
confirm=${EAGER_CONFIRM:-4}
core=${EAGER_CORE-45}
limit=${EAGER_LIMIT:-1.02}
layouts=${EAGER_LAYOUTS:-'0 1 10'}
chosen=${EAGER_CELLS:-}
shuffle=${EAGER_SHUFFLE:-1}
after_st=
if test -n "${EAGER_AFTER_ST:-}"; then
    after_st=$(cd "$(dirname "$EAGER_AFTER_ST")" && pwd)/$(basename "$EAGER_AFTER_ST") || exit 2
fi
WORK=${EAGER_WORK_DIR:-$(mktemp -d "${TMPDIR:-/tmp}/lazy-eager.XXXXXX")} || exit 1
mkdir -p "$WORK" || exit 1
WORK=$(cd "$WORK" && pwd)
# the samples of a whole run, or of the cells EAGER_CELLS chose
if test -n "$chosen"; then
    samples=$WORK/chosen.txt; confirmed=$WORK/chosen-confirm.txt
else
    samples=$WORK/cells.txt; confirmed=$WORK/confirm.txt
fi
libs=$VM_DIR
if test -d "$VM_DIR/lib"; then libs=$VM_DIR/lib:$VM_DIR; fi
pin=
if test -n "$core"; then pin="taskset -c $core"; fi
pharo() { # place args...: run Eager.image of the directory place
    place=$1; shift
    (cd "$place" && LD_LIBRARY_PATH="$libs${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
	$pin "$VM_DIR/pharo" --headless Eager.image --no-default-preferences "$@")
}

images=
for m in $layouts; do images="$images before-$m after-$m"; done

report() { # final files...: the table and the verdict of the cells of files; the candidates of the first rounds go to $WORK/candidates, the final marks to $WORK/marked
final=$1; shift
# with a rerun, its samples alone judge the candidates of the first rounds
rerun=
if test "$final" = 1 && test -f "$confirmed"; then rerun=$confirmed; fi
awk -v limit="$limit" -v pairLimit="$(echo "$limit" | awk '{ print 1 + ($1 - 1) / 2 }')" -v layouts="$layouts" -v final="$final" \
    -v marked="$WORK/marked" -v candidatesFile="$WORK/candidates" -v rerun="$rerun" -v chosen="${chosen:+1}" '
    # median of the values v[1..m] (sorted in place)
    function median(v, m,    i, j, x) {
      for (i = 2; i <= m; i++) { x = v[i]; for (j = i - 1; j >= 1 && v[j] > x; j--) v[j + 1] = v[j]; v[j + 1] = x }
      return m % 2 ? v[(m + 1) / 2] : (v[m / 2] + v[m / 2 + 1]) / 2 }
    # the paired ratios of cell k over the samples of set s (A: all, C: the rerun): P their median, SLOWER the layouts whose median is above pairLimit, NA their number
    function paired(s, k,    j, q, nr, nm, b, a, x, R, M, A) {
      SLOWER = 0; NA = 0
      nr = split(substr(rounds[s SUBSEP k], 2), R, SUBSEP)
      for (j = 1; j <= nl; j++) {
        nm = 0
        for (q = 1; q <= nr; q++) {
          b = s SUBSEP "before-" L[j] SUBSEP k SUBSEP R[q]; a = s SUBSEP "after-" L[j] SUBSEP k SUBSEP R[q]
          if ((b in rbest) && (a in rbest)) { x = rbest[a] / rbest[b]; M[++nm] = x; A[++NA] = x } }
        if (nm > 0 && median(M, nm) > pairLimit) SLOWER++ }
      P = NA > 0 ? median(A, NA) : 0 }
    BEGIN {
      if (rerun != "" && (getline line < candidatesFile) > 0) { nc = split(line, CL, "|"); for (i = 1; i <= nc; i++) if (CL[i] != "") cand[CL[i]] = 1 } }
    # a sample: <image>[@<round>] <operation> <class> <size> <ns>; no round: one round for the whole file
    { split($1, id, "@"); img = id[1]; rnd = (2 in id) ? id[2] : FILENAME
      key = $2 " " $3 " " $4; t = $5 + 0
      if (!(key in seen)) { seen[key] = 1; order[++n] = key }
      # the best times of the table and the geomeans come from the first rounds alone (the rerun samples only judge the candidates)
      k = img SUBSEP key; if (FILENAME != rerun && (!(k in best) || t < best[k])) best[k] = t
      nsets = (FILENAME == rerun) ? 2 : 1; S[1] = "A"; S[2] = "C"
      for (z = 1; z <= nsets; z++) {
        kr = S[z] SUBSEP k SUBSEP rnd; if (!(kr in rbest) || t < rbest[kr]) rbest[kr] = t
        if (!((S[z] SUBSEP key SUBSEP rnd) in rseen)) { rseen[S[z] SUBSEP key SUBSEP rnd] = 1; rounds[S[z] SUBSEP key] = rounds[S[z] SUBSEP key] SUBSEP rnd } } }
    END {
      if (n == 0) { printf "" > marked; print "eager: no cell measured: FAIL"; exit 1 }
      nl = split(layouts, L, " ")
      # a cell is marked when its paired median is above limit and at least half of the layouts (rounded up) are above pairLimit
      need = int((nl + 1) / 2)
      printf "%-15s %-17s %7s %9s %9s %9s %9s %7s %7s %5s\n", "operation", "class", "size", "best-bef", "worst-bef", "best-aft", "worst-aft", "aft/bef", "paired", "pairs"
      worst = 0; above = 0; g = 0; candidates = ""; marks = ""
      for (i = 1; i <= n; i++) {
        k = order[i]; split(k, f, " ")
        bb = 1e30; wb = 0; ba = 1e30; wa = 0
        for (j = 1; j <= nl; j++) {
          v = best["before-" L[j] SUBSEP k]; if (v < bb) bb = v; if (v > wb) wb = v
          w = best["after-" L[j] SUBSEP k]; if (w < ba) ba = w; if (w > wa) wa = w
          pg[j] += log(w / v) }
        r = ba / bb; g += log(r)
        paired("A", k); p = NA > 0 ? P : r; slower = SLOWER
        flag = ""
        # a candidate of the first rounds: paired above pairLimit (half the limit), whatever the layouts: it is rerun, and the rerun alone judges it against limit (a gate at limit itself on 2 rounds let real slowdowns of 2-9 % through)
        if (p > pairLimit) candidates = candidates (candidates == "" ? "" : "|") k " "
        if (rerun != "") {
          # judged on the rerun samples alone
          if ((k " ") in cand) { paired("C", k); flag = sprintf(" rerun %.3f %d/%d", P, SLOWER, nl); if (P > limit && SLOWER >= need) { above++; flag = flag " <"; marks = marks (marks == "" ? "" : "|") k " " } } }
        else if (p > limit) {
          flag = " ?"
          if (slower >= need) { above++; flag = " <"; marks = marks (marks == "" ? "" : "|") k " " } }
        if (r > worst) { worst = r; worstKey = k }
        printf "%-15s %-17s %7s %9.3f %9.3f %9.3f %9.3f %7.3f %7.3f %3d/%d%s\n", f[1], f[2], f[3], bb, wb, ba, wa, r, p, slower, nl, flag
      }
      for (j = 1; j <= nl; j++) printf "layout %s: geomean after/before %.4f\n", L[j], exp(pg[j] / n)
      if (!final) { printf "%s", candidates > candidatesFile }
      printf "%s", marks > marked
      if (marks != "") printf "marked: EAGER_CELLS=\x27%s\x27\n", marks
      # cells that EAGER_CELLS chose are no sample of the operations: their geomean is not judged
      what = chosen ? "chosen cells" : "cells"
      judged = chosen ? " (not judged)" : ""
      if (!final) { printf "eager (first rounds): %d %s, %d to rerun, %d marked, worst %.3f (%s), geomean after/before %.4f%s\n", n, what, split(candidates, CC, "|"), above, worst, worstKey, exp(g / n), judged; exit 0 }
      fail = above > 0 || (!chosen && exp(g / n) > limit)
      printf "eager: %d %s, %d marked, worst %.3f (%s), geomean after/before %.4f%s: %s\n", n, what, above, worst, worstKey, exp(g / n), judged, (fail ? "FAIL" : "PASS")
      exit fail }' "$@"
}
final_report() { # over the samples and, when there are any, the rerun ones (judged on their own: the candidates are those of the first rounds' samples)
    if test -f "$confirmed"; then
	report 0 "$samples" >/dev/null
	report 1 "$samples" "$confirmed"
    else
	report 1 "$samples"
    fi
}
if test -n "${EAGER_REPORT:-}"; then
    # a report of an existing work directory writes nothing there: its candidates and marks go to a scratch directory
    reportWork=$WORK
    WORK=$(mktemp -d "${TMPDIR:-/tmp}/eager-report.XXXXXX") || exit 1
    test -f "$reportWork/candidates" && cp "$reportWork/candidates" "$WORK/candidates"
    final_report
    status=$?
    rm -rf "$WORK"
    exit $status
fi

# stage image place: an empty directory place with a fresh copy of the image
# of $WORK/img/<image> (or, with no image, of the one given) and the links to
# the .sources files beside the given image
stage() {
    rm -rf "$2" && mkdir -p "$2" || exit 1
    if test -n "$1"; then
	cp "$WORK/img/$1/Eager.image" "$WORK/img/$1/Eager.changes" "$2/" || exit 1
    else
	cp "$IMAGE" "$2/Eager.image" || exit 1
	if test -f "${IMAGE%.image}.changes"; then cp "${IMAGE%.image}.changes" "$2/Eager.changes"; else : >"$2/Eager.changes"; fi
    fi
    for sources in "$(dirname "$IMAGE")"/*.sources; do
	if test -f "$sources"; then ln -sf "$sources" "$2/$(basename "$sources")"; fi
    done
}
# a new place to run in: WORK/run-<2 to 32 random hex digits> (a random length too)
newplace() {
    printf '%s/run-%s' "$WORK" "$(od -An -N"$(( $(od -An -N1 -tu1 /dev/urandom | tr -d ' \n') % 16 + 1 ))" -tx1 /dev/urandom | tr -d ' \n')"
}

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
build=$WORK/build
for dir in $images; do
    test -f "$WORK/img/$dir/Eager.image" && continue
    m=${dir#*-}
    stage '' "$build"
    # the probe class first (M = 0: a save with nothing more), so that what is
    # loaded after it lands at other places in each layout
    {
	echo '"the layout probe: a class of trivial methods, or nothing"'
	if test "$m" -gt 0; then
	    echo "| class | class := (Object << #ZzLayoutProbe) package: 'ZzLayoutProbe'; install."
	    echo "1 to: $m do: [ :i | class compile: 'zz' , i printString , ' ^ ' , i printString classified: 'probe' ]."
	    echo "Smalltalk globals at: #ZzLayoutProbePad put: (ByteArray new: $m * 4099)."
	    echo "Stdio stdout nextPutAll: 'probe ' , class selectors size printString; lf; flush."
	else
	    echo "Stdio stdout nextPutAll: 'probe 0'; lf; flush."
	fi
    } >"$WORK/probe-$m.st"
    pharo "$build" st --save --quit "$WORK/probe-$m.st" >"$WORK/$dir.probe" 2>&1
    if ! tr '\r' '\n' <"$WORK/$dir.probe" | grep -q "^probe $m\$"; then
	echo "FAIL: the probe class of $dir (see $WORK/$dir.probe)" >&2
	exit 1
    fi
    case $dir in
    before-*)
	pharo "$build" st --save --quit "$WORK/zz-probe.st" >"$WORK/$dir.load" 2>&1
	if ! tr '\r' '\n' <"$WORK/$dir.load" | grep -q '^zz-probe 60$'; then
	    echo "FAIL: loading the dummy package into $dir (see $WORK/$dir.load)" >&2
	    exit 1
	fi ;;
    after-*)
	(LAZY_ST_DIR=$ST LAZY_GROUPS=${EAGER_GROUPS:-Core}; export LAZY_ST_DIR LAZY_GROUPS
	 pharo "$build" st --save --quit "$ST/scripts/load.st") >"$WORK/$dir.load" 2>&1
	if ! grep -q '^Lazy: loaded, ' "$WORK/$dir.load"; then
	    echo "FAIL: loading lazy.st into $dir (see $WORK/$dir.load)" >&2
	    exit 1
	fi
	if test -n "$after_st"; then
	    pharo "$build" st --save --quit "$after_st" >"$WORK/$dir.after" 2>&1
	    if ! tr '\r' '\n' <"$WORK/$dir.after" | grep -q '^eager-after: ok'; then
		echo "FAIL: $after_st in $dir (see $WORK/$dir.after)" >&2
		exit 1
	    fi
	fi ;;
    esac
    mkdir -p "$WORK/img/$dir" && mv "$build/Eager.image" "$build/Eager.changes" "$WORK/img/$dir/" || exit 1
done
rm -rf "$build"
echo "image: $IMAGE"
first=$(echo $layouts | awk '{ print $1 }')
loaded=
if test -f "$WORK/after-$first.load"; then loaded=$(tr '\r' '\n' <"$WORK/after-$first.load" | grep '^Lazy: loaded, '); fi
echo "vm: $VM_DIR/pharo, core ${core:-none}, $rounds rounds, layouts $layouts, $(git -C "$ST" log -1 --format=%h 2>/dev/null || echo 'lazy.st') $loaded${after_st:+, after $after_st}${chosen:+, cells $chosen}"
if test "$rounds" -eq 0; then
    echo "images ready in $WORK/img"
    exit 0
fi

measure() { # rounds file tag first: time the cells (EAGER_CELLS) on every image, appending to file; the rounds are numbered from first
    round=1
    while test $round -le "$1"; do
	# (the order of the images: round n (counted over the first rounds and the rerun) starts 2 (n - 1)
	# images further, a whole layout pair at a time, and is reversed when n is even, so that in every
	# layout before-M runs just before after-M in one round and just after it in the next: with a
	# rotation of 3 images, layouts 0 and 10 always ran before-M first; a new place each round)
	n=$(($4 + round - 1))
	order=$(echo $images | awk -v r=$n '{ for (i = 0; i < NF; i++) o[i] = $(((i + (r - 1) * 2) % NF) + 1)
	    for (i = 0; i < NF; i++) printf "%s ", (r % 2 ? o[i] : o[NF - 1 - i]) }')
	place=$(newplace)
	# (the order of the cells: a new random one each round, the same for every image of the round)
	EAGER_SEED=0
	if test "$shuffle" != 0; then EAGER_SEED=$(( $(od -An -N3 -tu4 /dev/urandom | tr -d ' \n') + 1 )); fi
	export EAGER_SEED
	echo "round $3$round: $(basename "$place"), cell order $EAGER_SEED, images $order"
	for dir in $order; do
	    out=$WORK/$dir-$3$round.out
	    stage "$dir" "$place"
	    pharo "$place" st --quit "$ST/scripts/eager-regression.st" >"$out" 2>&1
	    if ! grep -q '^eager: done' "$out"; then
		echo "FAIL: $dir round $3$round (see $out)" >&2
		exit 1
	    fi
	    tr '\r' '\n' <"$out" | sed -n "s/^cell /$dir@$3$round /p" >>"$2"
	    # (the cells that take one sample, decided once from the first image run, a before image:
	    # every later run of every image samples each cell the same way)
	    if test "$EAGER_SLOW_FIXED" != 1; then
		EAGER_SLOW_CELLS=$(tr '\r' '\n' <"$out" | awk '$1 == "cell" && $6 == "slow" { printf "%s%s %s %s ", (n++ ? "|" : ""), $2, $3, $4 }')
		EAGER_SLOW_FIXED=1
		export EAGER_SLOW_CELLS EAGER_SLOW_FIXED
		echo "one sample (from $dir): ${EAGER_SLOW_CELLS:-none}"
	    fi
	done
	rm -rf "$place"
	round=$((round + 1))
    done
}

# decoys count: some cells that were not candidates, drawn at random (not the cells that took one
# sample), rerun with the candidates so that a candidate never runs alone or with candidates only
# (a rerun of the marked cells alone put every after-M of with:collect: over a ByteString of a
# million elements at 15.9-18.4 ns and every before-M at 14.1-14.7, which the full rounds had equal)
decoys() {
    awk -v want="$1" -v seed="$(od -An -N3 -tu4 /dev/urandom | tr -d ' \n')" -v candidates="$(cat "$WORK/candidates")" '
	BEGIN { nc = split(candidates, C, "|"); for (i = 1; i <= nc; i++) if (C[i] != "") cand[C[i]] = 1; srand(seed) }
	{ k = $2 " " $3 " " $4 " "; if ($6 == "slow") slow[k] = 1; if (!(k in seen)) { seen[k] = 1; order[++n] = k } }
	END { for (i = 1; i <= n; i++) if (!(order[i] in cand) && !(order[i] in slow)) pool[++m] = order[i]
	      for (i = m; i > 1; i--) { j = int(rand() * i) + 1; x = pool[i]; pool[i] = pool[j]; pool[j] = x }
	      for (i = 1; i <= m && i <= want; i++) printf "%s%s", (i > 1 ? "|" : ""), pool[i] }' "$samples"
}

: >"$samples"
rm -f "$confirmed" "$WORK/candidates"
EAGER_SLOW_FIXED=0
EAGER_SLOW_CELLS=
export EAGER_SLOW_FIXED EAGER_SLOW_CELLS
measure "$rounds" "$samples" '' 1
if test "$confirm" -gt 0; then
    report 0 "$samples"
    if test -s "$WORK/candidates"; then
	count=$(tr '|' '\n' <"$WORK/candidates" | grep -c .)
	want=$((2 * count)); if test $want -lt 6; then want=6; fi
	extra=$(decoys $want)
	echo "rerun of the $count candidates (paired above $(echo "$limit" | awk '{ print 1 + ($1 - 1) / 2 }')) with $(echo "$extra" | tr '|' '\n' | grep -c .) decoys: $confirm rounds"
	echo "decoys: $extra"
	: >"$confirmed"
	EAGER_CELLS=$(cat "$WORK/candidates")${extra:+|$extra}
	export EAGER_CELLS
	measure "$confirm" "$confirmed" c $((rounds + 1))
    fi
fi
final_report
