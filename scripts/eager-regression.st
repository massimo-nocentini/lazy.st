"eager-regression.st - time Pharo's eager collection operations in the image that runs it.

	pharo --headless X.image --no-default-preferences st --quit eager-regression.st

scripts/eager-regression.sh runs it on two copies of one image, one without lazy.st and one with
it loaded, to show that loading lazy.st makes no eager operation slower.

The operations: collect:, select:, reject:, detect:ifNone:, inject:into:, do:, with:collect:,
first:, allSatisfy: (with:collect: and first: only on the sequenceable collections, which have
them), on an Array, an OrderedCollection, an Interval, a ByteString, a Set and a Dictionary of 10,
1000 and 1,000,000 elements.  The blocks work on any element and keep or visit every element:
collect: [ :x | x ], select: [ :x | x ~~ nil ], reject: [ :x | x == nil ], detect: [ :x | x == nil ]
ifNone: [ nil ] (no match: a full scan), inject: 0 into: [ :a :x | a + 1 ], do: [ :x | k := k + 1 ],
with: c collect: [ :a :b | a ], first: size // 2, allSatisfy: [ :x | x ~~ nil ].

Each cell runs the operation reps times per sample (reps = 1,000,000 // size, at least 1, so that
a sample handles about a million elements), after a scavenge, or, for a million elements, after a
full garbage collection before every sample, throwaway or measured, and one throwaway sample
before the measured ones: a sample of a million elements allocates megabytes in old space, which
no scavenge frees, so a sample that ran first, or alone in a rerun, wrote to fresh pages (first:
over an OrderedCollection of a million elements took 3.0 ns per element alone and 1.2 after
another cell of a million elements), and the padding before each sample (see below) stayed in
old space while only the first measured sample came after a full collection.  The best of
EAGER_SAMPLES samples (5 by default) counts, except for the cells that take one sample (a full
garbage collection, then that sample, no throwaway one): with EAGER_SLOW_FIXED=1 the cells that
EAGER_SLOW_CELLS names (its form is EAGER_CELLS's), and no other whatever its time, so that every
image samples a cell the same way (eager-regression.sh takes the list from its first run, a
before image); else a cell whose first sample (the throwaway one for a million elements) takes
more than EAGER_SLOW seconds (5 by default), with that sample (Set select: of a million elements
takes more than a minute in Pharo 15: the rounds of eager-regression.sh repeat it instead).  It
prints one line per cell,

	cell <operation> <class> <size> <nanoseconds per element> [slow <samples>]

and 'eager: done'.  EAGER_CELLS (empty by default) keeps only the cells whose '<operation> <class>
<size> ' (with a space at the end) includes one of its alternatives, separated by |, from the
start of a word (so that 'collect: Array 10 ' keeps collect: and not with:collect:), for a
rerun ('do: Array 10 |collect: Set' keeps do: on the Array of 10 and collect: on every Set);
EAGER_EXCLUDE, of the same form, leaves out the cells it names.

Each cell runs on its own: the script runs at priority timingPriority - 1, so that no other
process of the image runs (and has the JIT compile its methods) while it measures, and it throws
away all machine code (Smalltalk vm voidCogVMState: methods, inline caches, PICs, the method
cache) before each cell, so that the cell's methods are compiled again, in the order the cell
runs them, with send sites that have seen only that cell's classes.  Without this, the time of a
cell depended on the image it ran in, the same way run after run (where the JIT had put the
methods since start-up, and which classes the send sites of do:, at: and value: had seen in the
cells before): up to 25 % on single cells between two saves of one image, 7.7 % in geometric
mean between the fastest and the slowest of three images that differ by a few trivial methods;
with it, 2.2 % (Pharo 15, Cog).
EAGER_ISOLATE=0 measures the old way.

The order of the cells: the table's (sizes, then classes, then operations), or, when EAGER_SEED is
a number other than 0, an order drawn from it (eager-regression.sh draws a new one each round and
gives it to every image of the round).  Each cell makes its own collection, and a throwaway sample
of the first cell of fewer than a million elements runs before the first cell measured
(EAGER_WARMUP=0 leaves it out).  Before each sample, a ByteArray of a random size (0-64 KiB, plus
600,000 bytes for a million elements, so that it is in old space as the sample's allocations are)
moves what the sample allocates, and is dropped after it (EAGER_SHIFT=0 leaves it out): with:collect:
over an Array of a million elements took 16.5, 17.0, 18.3 or 20.0 ns per element depending only on
the size of such a ByteArray, in an image with lazy.st as in one without it.  A cell could take one of two or three times on an image, run
after run, and another time on an image that differs only by what was loaded (collect: over an
Array of 10: 13.9, 15.6, 16.5 or 17.3 ns per element on Pharo 15, Cog), depending on what ran
before it and on the path of the image, not on the machine code, which is thrown away; with one
fixed order the first cell marked itself in every layout pair of a run.  A new order each round
gives each cell several states of the heap to take its best from.

No exclamation mark in this file: the chunk reader of st would split there."

| environment out lineEnd samples slow slowFixed slowCells taken filter exclude isolate seed random warmUp shift matches sizes makers operations cells measure |
environment := OSEnvironment current.
out := Stdio stdout.
lineEnd := OSPlatform current lineEnding.
samples := (environment at: 'EAGER_SAMPLES' ifAbsent: [ '5' ]) asNumber.
slow := (environment at: 'EAGER_SLOW' ifAbsent: [ '5' ]) asNumber * 1000000.
slowFixed := (environment at: 'EAGER_SLOW_FIXED' ifAbsent: [ '0' ]) = '1'.
slowCells := environment at: 'EAGER_SLOW_CELLS' ifAbsent: [ '' ].
filter := environment at: 'EAGER_CELLS' ifAbsent: [ '' ].
exclude := environment at: 'EAGER_EXCLUDE' ifAbsent: [ '' ].
isolate := (environment at: 'EAGER_ISOLATE' ifAbsent: [ '1' ]) ~= '0'.
seed := (environment at: 'EAGER_SEED' ifAbsent: [ '0' ]) asNumber.
warmUp := (environment at: 'EAGER_WARMUP' ifAbsent: [ '1' ]) ~= '0'.
shift := (environment at: 'EAGER_SHIFT' ifAbsent: [ '1' ]) ~= '0'.
isolate ifTrue: [ Processor activeProcess priority: Processor timingPriority - 1 ].
matches := [ :name :alternatives |
	(alternatives substrings: '|') anySatisfy: [ :each | ' ' , name , ' ' includesSubstring: ' ' , each ] ].
sizes := #( 10 1000 1000000 ).
makers := {
	#Array -> [ :n | (1 to: n) asArray ].
	#OrderedCollection -> [ :n | (1 to: n) asOrderedCollection ].
	#Interval -> [ :n | 1 to: n ].
	#ByteString -> [ :n | | s | s := ByteString new: n. 1 to: n do: [ :i | s at: i put: (Character value: 97 + (i \\ 26)) ]. s ].
	#Set -> [ :n | (1 to: n) asSet ].
	#Dictionary -> [ :n | | d | d := Dictionary new: n. 1 to: n do: [ :i | d at: i put: i ]. d ] }.
operations := {
	#collect: -> [ :c | c collect: [ :x | x ] ].
	#select: -> [ :c | c select: [ :x | x ~~ nil ] ].
	#reject: -> [ :c | c reject: [ :x | x == nil ] ].
	#detect:ifNone: -> [ :c | c detect: [ :x | x == nil ] ifNone: [ nil ] ].
	#inject:into: -> [ :c | c inject: 0 into: [ :a :x | a + 1 ] ].
	#do: -> [ :c | | k | k := 0. c do: [ :x | k := k + 1 ]. k ].
	#with:collect: -> [ :c | c with: c collect: [ :a :b | a ] ].
	#first: -> [ :c | c first: c size // 2 ].
	#allSatisfy: -> [ :c | c allSatisfy: [ :x | x ~~ nil ] ] }.

"the cells, in the order of the sizes, the classes and the operations, or shuffled by EAGER_SEED"
cells := OrderedCollection new.
sizes do: [ :size |
	makers do: [ :maker |
		operations do: [ :operation |
			| name |
			name := operation key , ' ' , maker key , ' ' , size printString.
			((filter isEmpty or: [ matches value: name value: filter ])
				and: [ exclude isEmpty or: [ (matches value: name value: exclude) not ] ]) ifTrue: [
				cells add: { size. maker. operation. name } ] ] ] ].
cells := cells asArray.
random := seed = 0 ifTrue: [ Random seed: 1 ] ifFalse: [ Random seed: seed ].
seed = 0 ifFalse: [
	cells size to: 2 by: -1 do: [ :i | cells swap: i with: (random next * i) floor + 1 ] ].
"measure: the best time of a cell in microseconds (nil when the collection lacks the operation) and its number of samples"
measure := [ :cell :count | | collection reps block best large sample isSlow |
	collection := cell second value value: cell first.
	reps := 1000000 // cell first max: 1.
	large := cell first >= 1000000.
	"whether the cell takes one sample, decided before the machine code is thrown away: matches run after it compiled substrings:, anySatisfy: and includesSubstring: first, before the cell's own methods, and made the 1e6 cells of every image run but the first 13-17 % slower (agy w5 A3)"
	isSlow := slowFixed and: [ slowCells notEmpty and: [ matches value: cell fourth value: slowCells ] ].
	(collection respondsTo: cell third key) ifTrue: [
		block := cell third value.
		isolate ifTrue: [ Smalltalk vm voidCogVMState ].
		taken := 0.
		"one sample: a scavenge (a full garbage collection for a million elements, whose samples allocate in old space, which a scavenge does not free: the same before every sample of such a cell, throwaway or measured, so that each finds the old space that the one before used, and the padding before it is freed), a ByteArray of a random size before it (in eden, or in old space for a million elements), dropped after it, then the operation reps times"
		sample := [ | started elapsed pad |
			large
				ifTrue: [ Smalltalk garbageCollect ]
				ifFalse: [ Smalltalk garbageCollectMost ].
			shift ifTrue: [ pad := ByteArray new: (large ifTrue: [ 600000 ] ifFalse: [ 0 ]) + (random next * 65536) floor ].
			started := Time microsecondClockValue.
			reps timesRepeat: [ block value: collection ].
			elapsed := Time microsecondClockValue - started.
			pad := nil.
			elapsed ].
		isSlow
			ifTrue: [
				"a cell that takes one sample in every image: the sample alone, no warm-up (a 30-70 s cell), as the first image took it (its own scavenge or, for a million elements, full garbage collection before it: a second one here made the later images differ from the first)"
				best := sample value.
				taken := 1 ]
			ifFalse: [
				large ifTrue: [ | last |
					"one throwaway sample, so that the first measured one finds old space that a sample of this cell used, as the later ones do (first: over an OrderedCollection of a million elements took 3.0 ns per element on fresh pages, 1.2 after another sample); without EAGER_SLOW_CELLS, a throwaway sample that takes more than slow makes it the cell's one sample"
					last := sample value.
					(slowFixed not and: [ last > slow ]) ifTrue: [
						taken := 1.
						best := last ] ].
				[ taken < count and: [ taken = 0 or: [ slowFixed or: [ best <= slow ] ] ] ] whileTrue: [ | elapsed |
					elapsed := sample value.
					taken := taken + 1.
					best := best
						        ifNil: [ elapsed ]
						        ifNotNil: [ best min: elapsed ] ] ] ].
	best ].
"a throwaway sample of the first cell of fewer than a million elements, so that the first cell measured is not the first one run after start-up"
warmUp ifTrue: [ cells detect: [ :cell | cell first < 1000000 ] ifFound: [ :cell | measure value: cell value: 1 ] ifNone: [ ] ].
cells do: [ :cell | | best |
	best := measure value: cell value: samples.
	best ifNotNil: [
		out
			nextPutAll: 'cell '; nextPutAll: cell fourth; nextPutAll: ' ';
			nextPutAll: ((best * 1000 / ((1000000 // cell first max: 1) * cell first)) asFloat printShowingDecimalPlaces: 3).
		taken < samples ifTrue: [ out nextPutAll: ' slow ' , taken printString ].
		out nextPutAll: lineEnd; flush ] ].
out nextPutAll: 'eager: done'; nextPutAll: lineEnd; flush
