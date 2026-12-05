"
I am the benchmark of lazy sequences over PCRE2 (WP-B7 of the design): `\d+` over a ByteString of `count` numbers (`'1 2 3 ... '`, 6.9 MB for a million, the default), with the JIT natively and PCRE2's interpreter on WebAssembly.

- early stop, the first 1000 matches (`repeat` per sample, 50 by default): `matchesIn:do:` left by a non-local return (`take1000-hand`, 1.3 ms on Cog in the design's measurements, 4 ms on WebAssembly: one call finds 4096 matches), the cursor's `next` 1000 times (`take1000-cursor`), `((re lazyMatchesIn: s) take: 1000) asArray` (`take1000-lazy`) and the same over `lazyRangesIn:` (`take1000-lazy-ranges`);
- full walk, summing the starts: `matchesIn:do:` (`full-hand`), `(re lazyMatchesIn: s) inject:into:` (`full-lazy`, push), a loop over its `cursor` (`full-lazy-pull`), the `PCRE2MatchCursor`'s `do:` (`full-cursor`), and eager `(re matchesIn: s) inject:into:` (`full-eager`).

Each case runs once to warm up; then `reps` rounds (5 by default) take one sample of every case in turn, each after a full GC; the best sample of a case counts. One line per case:

	B7 <case> <ms per pipeline> ms <ns per match> ns/match check <value>

then the verdicts: `B7 take1000-lazy <ms> ms (<= 1.31 ms on Cog, 4 ms else): PASS|FAIL` and `B7 full-lazy/full-hand <ratio> (<= 1.10): PASS|FAIL`, and `LAZY B7: <VM> count=<n>: PASS|FAIL`.

	LazyPCRE2Benchmark new runOn: Transcript
"
Class {
	#name : 'LazyPCRE2Benchmark',
	#superclass : 'Object',
	#instVars : [
		'count',
		'reps',
		'repeat',
		'results'
	],
	#category : 'Lazy-PCRE2-Benchmarks',
	#package : 'Lazy-PCRE2-Benchmarks'
}

{ #category : 'accessing' }
LazyPCRE2Benchmark >> count: anInteger [
	"The numbers of the subject (a million by default)"

	count := anInteger
]

{ #category : 'running' }
LazyPCRE2Benchmark >> first: anInteger of: aRegex in: aSubject [
	"The sum of the starts of the first anInteger matches, by a non-local return from matchesIn:do:"

	| n sum |
	n := 0.
	sum := 0.
	aRegex matchesIn: aSubject do: [ :each |
		sum := sum + each start.
		n := n + 1.
		n = anInteger ifTrue: [ ^ sum ] ].
	^ sum
]

{ #category : 'initialization' }
LazyPCRE2Benchmark >> initialize [

	super initialize.
	count := 1000000.
	reps := 5.
	repeat := 50.
	results := OrderedCollection new
]

{ #category : 'testing' }
LazyPCRE2Benchmark >> isCog [

	^ Smalltalk vm version lines first beginsWith: 'CoInterpreter'
]

{ #category : 'accessing' }
LazyPCRE2Benchmark >> repeat: anInteger [
	"The early stops per sample (50 by default)"

	repeat := anInteger
]

{ #category : 'accessing' }
LazyPCRE2Benchmark >> reps: anInteger [

	reps := anInteger
]

{ #category : 'accessing' }
LazyPCRE2Benchmark >> results [
	"{ case. ms per pipeline. ns per match. check } for each case"

	^ results
]

{ #category : 'running' }
LazyPCRE2Benchmark >> runOn: aStream [
	"Time the cases, print a line for each and the verdicts; answer whether both passed"

	| subject regex sumOf take ratio limit passed |
	subject := String new: count * 7 streamContents: [ :stream |
		           1 to: count do: [ :i |
			           stream
				           print: i;
				           space ] ].
	regex := PCRE2 compile: '\d+'.
	sumOf := [ :matches | matches inject: 0 into: [ :sum :each | sum + each start ] ].
	aStream
		nextPutAll: 'VM ';
		nextPutAll: Smalltalk vm version lines first;
		nextPutAll: ' count=';
		print: count;
		nextPutAll: ' bytes=';
		print: subject size;
		nextPutAll: ' reps=';
		print: reps;
		nextPutAll: ' repeat=';
		print: repeat;
		nextPutAll: ' jit=';
		print: (regex jitStatus at: 0);
		cr;
		flush.
	self time: {
			{ 'take1000-hand'. repeat. [ self first: 1000 of: regex in: subject ] }.
			{ 'take1000-cursor'. repeat. [
			  | cursor sum |
			  cursor := regex matchCursorIn: subject.
			  sum := 0.
			  1000 timesRepeat: [ sum := sum + cursor next start ].
			  cursor close.
			  sum ] }.
			{ 'take1000-lazy'. repeat. [ sumOf value: ((regex lazyMatchesIn: subject) take: 1000) asArray ] }.
			{ 'take1000-lazy-ranges'. repeat. [ ((regex lazyRangesIn: subject) take: 1000) asArray inject: 0 into: [ :sum :each | sum + each first ] ] }.
			{ 'full-hand'. 1. [
			  | sum |
			  sum := 0.
			  regex matchesIn: subject do: [ :each | sum := sum + each start ].
			  sum ] }.
			{ 'full-lazy'. 1. [ sumOf value: (regex lazyMatchesIn: subject) ] }.
			{ 'full-lazy-pull'. 1. [
			  | cursor sum each |
			  cursor := (regex lazyMatchesIn: subject) cursor.
			  sum := 0.
			  [ (each := cursor next) notNil ] whileTrue: [ sum := sum + each start ].
			  sum ] }.
			{ 'full-cursor'. 1. [
			  | sum |
			  sum := 0.
			  (regex matchCursorIn: subject) do: [ :each | sum := sum + each start ].
			  sum ] }.
			{ 'full-eager'. 1. [ sumOf value: (regex matchesIn: subject) ] } } on: aStream.
	take := self msOf: 'take1000-lazy'.
	limit := self isCog
		         ifTrue: [ 1.31 ]
		         ifFalse: [ 4 ].
	ratio := (self msOf: 'full-lazy') / (self msOf: 'full-hand').
	passed := take <= limit and: [ ratio <= 1.1 ].
	aStream
		nextPutAll: 'B7 take1000-lazy ';
		nextPutAll: (take printShowingDecimalPlaces: 3);
		nextPutAll: ' ms (<= ';
		print: limit;
		nextPutAll: ' ms on ';
		nextPutAll: (self isCog
				 ifTrue: [ 'Cog' ]
				 ifFalse: [ 'this VM' ]);
		nextPutAll: '): ';
		nextPutAll: (take <= limit
				 ifTrue: [ 'PASS' ]
				 ifFalse: [ 'FAIL' ]);
		cr;
		nextPutAll: 'B7 full-lazy/full-hand ';
		nextPutAll: (ratio printShowingDecimalPlaces: 3);
		nextPutAll: ' (<= 1.10): ';
		nextPutAll: (ratio <= 1.1
				 ifTrue: [ 'PASS' ]
				 ifFalse: [ 'FAIL' ]);
		cr;
		nextPutAll: 'LAZY B7: ';
		nextPutAll: Smalltalk vm version lines first;
		nextPutAll: ' count=';
		print: count;
		nextPutAll: ': ';
		nextPutAll: (passed
				 ifTrue: [ 'PASS' ]
				 ifFalse: [ 'FAIL' ]);
		cr;
		flush.
	^ passed
]

{ #category : 'accessing' }
LazyPCRE2Benchmark >> msOf: aString [

	^ (results detect: [ :each | each first = aString ]) second
]

{ #category : 'running' }
LazyPCRE2Benchmark >> time: anArray on: aStream [
	"Time the cases of anArray ({ label. runs per sample. block }): each once to warm up, then reps rounds of one sample of every case in turn, each after a full GC; the best sample counts"

	| checks best |
	checks := anArray collect: [ :case |
		          Smalltalk garbageCollect.
		          case third value ].
	best := Array new: anArray size.
	reps timesRepeat: [
		anArray withIndexDo: [ :case :index |
			| start elapsed |
			Smalltalk garbageCollect.
			start := Time microsecondClockValue.
			case second timesRepeat: [ case third value ].
			elapsed := Time microsecondClockValue - start.
			best at: index put: ((best at: index)
					 ifNil: [ elapsed ]
					 ifNotNil: [ :previous | previous min: elapsed ]) ] ].
	anArray withIndexDo: [ :case :index |
		| ms perMatch matches |
		ms := (best at: index) / 1000.0 / case second.
		matches := (case first beginsWith: 'take')
			           ifTrue: [ 1000 ]
			           ifFalse: [ count ].
		perMatch := ms * 1000000.0 / matches.
		results add: {
				case first.
				ms.
				perMatch.
				(checks at: index) }.
		aStream
			nextPutAll: 'B7 ';
			nextPutAll: case first;
			nextPutAll: ' ';
			nextPutAll: (ms printShowingDecimalPlaces: 3);
			nextPutAll: ' ms ';
			nextPutAll: (perMatch printShowingDecimalPlaces: 1);
			nextPutAll: ' ns/match check ';
			print: (checks at: index);
			cr;
			flush ]
]
