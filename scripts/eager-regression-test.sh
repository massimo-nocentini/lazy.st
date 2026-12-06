#!/bin/sh
# eager-regression-test.sh - the verdicts of eager-regression.sh's report, on made-up timings
#
#   sh scripts/eager-regression-test.sh
#
# Runs the report of scripts/eager-regression.sh (EAGER_REPORT=1, no VM, no
# image) over cells.txt and confirm.txt files written here: 150 cells, the
# layouts 0 1 10, before and after, and checks the final line and the status:
#
#   equal         every cell the same in every image: PASS
#   one-cell      one cell 10 % slower in every image with lazy.st, the
#                 others equal (geomean 1.0006): FAIL, on the cell
#   confirmed     the same, and a rerun (confirm.txt) where that cell is as
#                 slow again: FAIL
#   cleared       the same first rounds, and a rerun where that cell is
#                 equal: PASS (a cell's time is its best sample)
#   geomean       every cell 3 % slower with lazy.st than the best layout
#                 without it, but inside the spread of the layouts without
#                 it (no cell marked): FAIL, on the geometric mean
#   hidden        one cell 3 % slower with lazy.st in each layout (after-M
#                 = 1.03 before-M), while the layouts spread by 10 % before
#                 and after (the best after is faster than the slowest
#                 before): FAIL, on the cell
#   noise         the before layouts spread by 10 %, and one cell 5 % slower
#                 with lazy.st than the best of them, in every after layout
#                 (aft/bef 1.05, but only the pair of layout 0 slower): PASS,
#                 unmarked
#   chosen        EAGER_CELLS set: the samples of 5 chosen cells
#                 (chosen.txt), each 3 % slower as in geomean (geomean
#                 1.03, no cell marked): PASS, the geomean not judged; the
#                 whole run's cells.txt beside it, the geomean case's, is
#                 kept and still FAILs without EAGER_CELLS
#   chosen-marked EAGER_CELLS set, chosen.txt of 5 cells where one is 10 %
#                 slower in every image with lazy.st: FAIL, on the cell
#   lucky         one cell 10 % faster in every image without lazy.st in one
#                 round of two and of a rerun of four, as when the state of a
#                 round favours them (best before / best after 1.111, but in
#                 the other rounds equal): PASS, unmarked (a cell is judged
#                 on the median of after-M / before-M over the rounds)
#   two-layouts   one cell 4 % slower with lazy.st in two layouts of three,
#                 0.5 % in the third, no rerun: FAIL, on the cell (a mark
#                 needs half of the layouts, rounded up, not all of them:
#                 the rule that wanted every layout passed it unmarked)
#   two-layouts-cleared  the same first rounds, and a rerun where that cell
#                 (with a decoy) is equal: PASS (the rerun judges alone)
#   one-layout    one cell 10 % slower in one layout of three only: PASS,
#                 not even rerun (the paired median is 1)
#
# Prints 'eager-regression-test: PASS' (status 0) or the failed cases
# (status 1).  Works in a new directory of TMPDIR.

DIR=$(cd "$(dirname "$0")" && pwd)
WORK=$(mktemp -d "${TMPDIR:-/tmp}/lazy-eager-test.XXXXXX") || exit 1
failed=0

# cells <file> <slow-cell-factor> <after-factor> <before-spread> [<after-spread> [<round> [<rounds>]]]:
# the samples of 150 cells (op0..op49 x 3 sizes), one sample per image in each of <rounds> rounds
# (2 by default) named <round>1, <round>2, ... (r by default; eager-regression.sh names the rounds
# of a rerun c1, c2, ...); the cell 'op7 Array 1000' is multiplied by <slow-cell-factor> in the
# after images; every after time by <after-factor>; the before layouts 0, 1 and 10 by 1,
# 1 + <before-spread> / 2 and 1 + <before-spread>, the after layouts likewise by <after-spread>
# (0 by default); round k by 1 + (k - 1) / 100
cells() {
    awk -v slow="$2" -v aft="$3" -v spread="$4" -v aspread="${5:-0}" -v round="${6:-r}" -v rounds="${7:-2}" 'BEGIN {
	split("0 1 10", L, " ")
	for (op = 0; op < 50; op++) for (s = 1; s <= 3; s++) {
	    size = (s == 1 ? 10 : (s == 2 ? 1000 : 1000000)); base = 10 + op + s
	    for (j = 1; j <= 3; j++) for (k = 0; k < rounds; k++) {
		b = base * (1 + spread * (j - 1) / 2) * (1 + k / 100)
		a = base * aft * (1 + aspread * (j - 1) / 2) * (1 + k / 100)
		if (op == 7 && size == 1000) a = a * slow
		printf "before-%s@%s%d op%d Array %d %.4f\n", L[j], round, k + 1, op, size, b
		printf "after-%s@%s%d op%d Array %d %.4f\n", L[j], round, k + 1, op, size, a } } }' >"$1"
}

# check <case> <expected PASS|FAIL> <expected text in the final line> [<EAGER_CELLS>]
check() {
    out=$(EAGER_CELLS=${4:-} EAGER_REPORT=1 EAGER_WORK_DIR="$WORK/$1" sh "$DIR/eager-regression.sh" "$WORK" "$WORK/none.image")
    status=$?
    line=$(echo "$out" | tail -1)
    want=0
    if test "$2" = FAIL; then want=1; fi
    case $line in
    *": $2") ;;
    *) echo "case $1: expected $2, got: $line"; failed=1; return ;;
    esac
    if test $status -ne $want; then echo "case $1: status $status, expected $want"; failed=1; return; fi
    case $line in
    *"$3"*) ;;
    *) echo "case $1: expected '$3' in: $line"; failed=1; return ;;
    esac
    echo "case $1: $line"
}

for c in equal one-cell confirmed cleared geomean hidden noise chosen chosen-marked lucky; do mkdir -p "$WORK/$c" || exit 1; done
cells "$WORK/equal/cells.txt" 1 1 0
check equal PASS '150 cells, 0 marked'
cells "$WORK/one-cell/cells.txt" 1.10 1 0
check one-cell FAIL '1 marked, worst 1.100 (op7 Array 1000)'
cells "$WORK/confirmed/cells.txt" 1.10 1 0
cells "$WORK/confirmed/confirm.txt" 1.10 1 0 0 c 4
grep ' op7 Array 1000 ' "$WORK/confirmed/confirm.txt" >"$WORK/confirmed/c" && mv "$WORK/confirmed/c" "$WORK/confirmed/confirm.txt"
check confirmed FAIL '1 marked, worst 1.100 (op7 Array 1000)'
cells "$WORK/cleared/cells.txt" 1.10 1 0
cells "$WORK/cleared/confirm.txt" 1 1 0 0 c 4
grep ' op7 Array 1000 ' "$WORK/cleared/confirm.txt" >"$WORK/cleared/c" && mv "$WORK/cleared/c" "$WORK/cleared/confirm.txt"
check cleared PASS '150 cells, 0 marked'
cells "$WORK/geomean/cells.txt" 1 1.03 0.10
check geomean FAIL '0 marked'
cells "$WORK/hidden/cells.txt" 1.03 1 0.10 0.10
check hidden FAIL '1 marked, worst 1.030 (op7 Array 1000)'
cells "$WORK/noise/cells.txt" 1.05 1 0.10
check noise PASS '150 cells, 0 marked, worst 1.050 (op7 Array 1000)'
# the 5 cells op5..op9 Array 1000
five='^[a-z]*-[0-9]*@r[0-9]* op[5-9] Array 1000 '
cells "$WORK/chosen/cells.txt" 1 1.03 0.10
grep "$five" "$WORK/chosen/cells.txt" >"$WORK/chosen/chosen.txt"
check chosen PASS '5 chosen cells, 0 marked, worst 1.030 (op5 Array 1000), geomean after/before 1.0300 (not judged)' 'op5 Array 1000 |op6 Array 1000 |op7 Array 1000 |op8 Array 1000 |op9 Array 1000 '
mv "$WORK/chosen" "$WORK/chosen-whole"
check chosen-whole FAIL '150 cells, 0 marked'
mkdir -p "$WORK/chosen-marked" || exit 1
cells "$WORK/chosen-marked/c" 1.10 1 0
grep "$five" "$WORK/chosen-marked/c" >"$WORK/chosen-marked/chosen.txt"
check chosen-marked FAIL '5 chosen cells, 1 marked, worst 1.100 (op7 Array 1000)' 'op5 Array 1000 |op6 Array 1000 |op7 Array 1000 |op8 Array 1000 |op9 Array 1000 '

mkdir -p "$WORK/lucky" || exit 1
cells "$WORK/lucky/c" 1 1 0
awk '$1 ~ /^before-.*@r1$/ && $2 == "op7" && $4 == 1000 { $5 = sprintf("%.4f", $5 * 0.9) } { print }' "$WORK/lucky/c" >"$WORK/lucky/cells.txt"
cells "$WORK/lucky/c" 1 1 0 0 c 4
awk '$2 == "op7" && $4 == 1000 { if ($1 ~ /^before-.*@c1$/) $5 = sprintf("%.4f", $5 * 0.9); print }' "$WORK/lucky/c" >"$WORK/lucky/confirm.txt"
check lucky PASS '150 cells, 0 marked, worst 1.111 (op7 Array 1000)'

# per-layout factors of op7 Array 1000 in the after images: <file-in> <file-out> <f0> <f1> <f10>
layoutwise() {
    awk -v f0="$3" -v f1="$4" -v f10="$5" '$2 == "op7" && $4 == 1000 && $1 ~ /^after-/ {
	split($1, id, "@"); m = substr(id[1], 7); f = (m == "0" ? f0 : (m == "1" ? f1 : f10)); $5 = sprintf("%.4f", $5 * f) } { print }' "$1" >"$2"
}
for c in two-layouts two-layouts-cleared one-layout; do mkdir -p "$WORK/$c" || exit 1; done
cells "$WORK/two-layouts/c" 1 1 0
layoutwise "$WORK/two-layouts/c" "$WORK/two-layouts/cells.txt" 1.04 1.04 1.005
check two-layouts FAIL '1 marked, worst 1.005 (op7 Array 1000)'
cp "$WORK/two-layouts/cells.txt" "$WORK/two-layouts-cleared/cells.txt"
cells "$WORK/two-layouts-cleared/c" 1 1 0 0 c 4
grep -e ' op7 Array 1000 ' -e ' op3 Array 10 ' "$WORK/two-layouts-cleared/c" >"$WORK/two-layouts-cleared/confirm.txt"
check two-layouts-cleared PASS '150 cells, 0 marked'
cells "$WORK/one-layout/c" 1 1 0
layoutwise "$WORK/one-layout/c" "$WORK/one-layout/cells.txt" 1.10 1 1
check one-layout PASS '150 cells, 0 marked'

rm -rf "$WORK"
if test $failed = 0; then echo 'eager-regression-test: PASS'; else echo 'eager-regression-test: FAIL'; fi
exit $failed
