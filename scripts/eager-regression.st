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
a sample handles about a million elements), after a scavenge (and, for a million elements, a full
garbage collection before the first sample); the best of EAGER_SAMPLES samples (5 by default)
counts, except that a cell whose first sample takes more than EAGER_SLOW seconds (5 by default)
takes that one sample only (Set select: of a million elements takes more than a minute in Pharo
15: the rounds of eager-regression.sh repeat it instead).  It prints one line per cell,

	cell <operation> <class> <size> <nanoseconds per element> [slow <samples>]

and 'eager: done'.  EAGER_CELLS (empty by default) keeps only the cells whose '<operation> <class>
<size> ' (with a space at the end) includes one of its alternatives, separated by |, for a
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
EAGER_ISOLATE=0 measures the old way.  No exclamation mark in this file: the chunk reader of st
would split there."

| environment out lineEnd samples slow taken filter exclude isolate matches sizes makers operations |
environment := OSEnvironment current.
out := Stdio stdout.
lineEnd := OSPlatform current lineEnding.
samples := (environment at: 'EAGER_SAMPLES' ifAbsent: [ '5' ]) asNumber.
slow := (environment at: 'EAGER_SLOW' ifAbsent: [ '5' ]) asNumber * 1000000.
filter := environment at: 'EAGER_CELLS' ifAbsent: [ '' ].
exclude := environment at: 'EAGER_EXCLUDE' ifAbsent: [ '' ].
isolate := (environment at: 'EAGER_ISOLATE' ifAbsent: [ '1' ]) ~= '0'.
isolate ifTrue: [ Processor activeProcess priority: Processor timingPriority - 1 ].
matches := [ :name :alternatives |
	(alternatives substrings: '|') anySatisfy: [ :each | name , ' ' includesSubstring: each ] ].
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

sizes do: [ :size |
	makers do: [ :maker |
		| collection reps |
		collection := maker value value: size.
		reps := 1000000 // size max: 1.
		operations do: [ :operation |
			| name best |
			name := operation key , ' ' , maker key , ' ' , size printString.
			((collection respondsTo: operation key) and: [ (filter isEmpty or: [ matches value: name value: filter ])
				and: [ exclude isEmpty or: [ (matches value: name value: exclude) not ] ] ]) ifTrue: [
				| block |
				block := operation value.
				isolate ifTrue: [ Smalltalk vm voidCogVMState ].
				size >= 1000000 ifTrue: [ Smalltalk garbageCollect ].
				best := nil.
				taken := 0.
				[ taken < samples and: [ taken = 0 or: [ best <= slow ] ] ] whileTrue: [
					| started elapsed |
					Smalltalk garbageCollectMost.
					started := Time microsecondClockValue.
					reps timesRepeat: [ block value: collection ].
					elapsed := Time microsecondClockValue - started.
					taken := taken + 1.
					best := best ifNil: [ elapsed ] ifNotNil: [ best min: elapsed ] ].
				out
					nextPutAll: 'cell '; nextPutAll: name; nextPutAll: ' ';
					nextPutAll: ((best * 1000 / (reps * size)) asFloat printShowingDecimalPlaces: 3).
				taken < samples ifTrue: [ out nextPutAll: ' slow ' , taken printString ].
				out nextPutAll: lineEnd; flush ] ] ] ].
out nextPutAll: 'eager: done'; nextPutAll: lineEnd; flush
