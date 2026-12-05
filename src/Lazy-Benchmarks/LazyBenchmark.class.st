"
I am the benchmark of the pipelines of the design study (U-lazy 2.1): over `1 to: n` (a million by default), `collect: [ :x | x * 3 ]` then `select: [ :x | x odd ]`, then the sum of every element (W1) or of the first 1000 (W2, an early stop). The lazy cases run the pipeline through the pull path (a `LazyCursor` read with `next`, or its `do:`) and the push path (`do:`, `inject:into:`); the reference cases are a loop that calls the same two blocks (the floor of any pipeline of blocks) and Pharo's eager `collect:`/`select:` from an Interval and from an Array.

	LazyBenchmark new runOn: Transcript.
	LazyBenchmark new n: 100000; reps: 3; runOn: Stdio stdout.

Each case runs once to warm up, then `reps` samples (5 by default), each after `Smalltalk garbageCollectMost`; the best sample counts. A W2 sample runs its pipeline `repeat` times (100 by default), so that a clock that ticks in milliseconds (the WebAssembly VM's) still measures it. One line per case:

	PIPE <case> <ms per pipeline> ms <ns per source element> ns/elt check <sum> [ref <reference> ratio <time / reference>]

The reference is what the prototype of the design study measured for the same case (W1-pull, W1-push, W2-pull and W2-push: the pull and push lazy cases with a next loop and do:; the variants W1-pull-do and the inject:into: cases have none) on the same kind of VM (`SP/phase2/lazy/results/pipe-cog.txt` on the Cog VM, `pipe-wasm.txt` on the StackInterpreter of the WebAssembly VM): nanoseconds per element for W1, milliseconds per pipeline for W2 (the WebAssembly clock measured less than 1 ms there: 1 ms is the reference). References are printed only for n = 1,000,000. The last line,

	LAZY BENCH: <VM> n=<n>: worst lazy ratio <ratio> (<case>), floor ratio <ratio of W1-fused-blocks>

gives the worst ratio of the lazy cases, and the ratio of the floor, which shows how much faster or slower this host is than the one of the study.
"
Class {
	#name : 'LazyBenchmark',
	#superclass : 'Object',
	#instVars : [
		'n',
		'reps',
		'repeat',
		'collectBlock',
		'selectBlock',
		'results'
	],
	#category : 'Lazy-Benchmarks',
	#package : 'Lazy-Benchmarks'
}

{ #category : 'cases' }
LazyBenchmark >> cases [
	"Label -> { block answering the sum. runs per sample }"

	| f p |
	f := collectBlock.
	p := selectBlock.
	^ {
		  'W1-fused-blocks' -> {
			  [ | sum |
			  sum := 0.
			  1 to: n do: [ :i |
				  | y |
				  y := f value: i.
				  (p value: y) ifTrue: [ sum := sum + y ] ].
			  sum ].
			  1 }.
		  'W1-eager-interval' -> {
			  [ (((1 to: n) collect: f) select: p) inject: 0 into: [ :a :b | a + b ] ].
			  1 }.
		  'W1-eager-array' -> {
			  [ | array |
			  array := Array new: n.
			  1 to: n do: [ :i | array at: i put: i ].
			  ((array collect: f) select: p) inject: 0 into: [ :a :b | a + b ] ].
			  1 }.
		  'W1-pull' -> {
			  [ | cursor sum each |
			  cursor := (((1 to: n) lazy collect: f) select: p) cursor.
			  sum := 0.
			  [ (each := cursor next) notNil ] whileTrue: [ sum := sum + each ].
			  sum ].
			  1 }.
		  'W1-pull-do' -> {
			  [ | sum |
			  sum := 0.
			  (((1 to: n) lazy collect: f) select: p) cursor do: [ :each | sum := sum + each ].
			  sum ].
			  1 }.
		  'W1-push' -> {
			  [ | sum |
			  sum := 0.
			  (((1 to: n) lazy collect: f) select: p) do: [ :each | sum := sum + each ].
			  sum ].
			  1 }.
		  'W1-push-inject' -> {
			  [ (((1 to: n) lazy collect: f) select: p) inject: 0 into: [ :a :b | a + b ] ].
			  1 }.
		  'W2-eager-interval' -> {
			  [ ((((1 to: n) collect: f) select: p) first: 1000) inject: 0 into: [ :a :b | a + b ] ].
			  1 }.
		  'W2-pull' -> {
			  [ | cursor sum each |
			  cursor := ((((1 to: n) lazy collect: f) select: p) take: 1000) cursor.
			  sum := 0.
			  [ (each := cursor next) notNil ] whileTrue: [ sum := sum + each ].
			  sum ].
			  repeat }.
		  'W2-push' -> {
			  [ | sum |
			  sum := 0.
			  ((((1 to: n) lazy collect: f) select: p) take: 1000) do: [ :each | sum := sum + each ].
			  sum ].
			  repeat }.
		  'W2-push-inject' -> {
			  [ ((((1 to: n) lazy collect: f) select: p) take: 1000) inject: 0 into: [ :a :b | a + b ] ].
			  repeat } }
]

{ #category : 'initialization' }
LazyBenchmark >> initialize [

	super initialize.
	n := 1000000.
	reps := 5.
	repeat := 100.
	collectBlock := [ :x | x * 3 ].
	selectBlock := [ :x | x odd ].
	results := OrderedCollection new
]

{ #category : 'testing' }
LazyBenchmark >> isCog [
	"Whether the VM is the Cog VM (else the StackInterpreter, as the WebAssembly VM)"

	^ Smalltalk vm version lines first beginsWith: 'CoInterpreter'
]

{ #category : 'running' }
LazyBenchmark >> measure: aBlock runs: anInteger [
	"{ best microseconds of reps samples of anInteger runs of aBlock, after a warm-up run. aBlock's value }"

	| result best |
	result := aBlock value.
	best := nil.
	reps timesRepeat: [
		| start elapsed |
		Smalltalk garbageCollectMost.
		start := Time microsecondClockValue.
		anInteger timesRepeat: [ aBlock value ].
		elapsed := Time microsecondClockValue - start.
		best := best
			        ifNil: [ elapsed ]
			        ifNotNil: [ :previous | previous min: elapsed ] ].
	^ {
		  best.
		  result }
]

{ #category : 'accessing' }
LazyBenchmark >> n: anInteger [

	n := anInteger
]

{ #category : 'accessing' }
LazyBenchmark >> references [
	"Case -> { on the Cog VM. on the StackInterpreter (WebAssembly) }: ns per element for W1, ms per pipeline for W2 (pipe-cog.txt, pipe-wasm.txt; n = 1,000,000)"

	^ Dictionary newFrom: {
			  ('W1-fused-blocks' -> #( 15.5 114.0 )).
			  ('W1-eager-interval' -> #( 156.7 319.0 )).
			  ('W1-eager-array' -> #( 228.9 431.0 )).
			  ('W1-pull' -> #( 26.3 192.0 )).
			  ('W1-push' -> #( 29.2 143.0 )).
			  ('W2-eager-interval' -> #( 153.25 204.0 )).
			  ('W2-pull' -> #( 0.06 1.0 )).
			  ('W2-push' -> #( 0.06 1.0 )) }
]

{ #category : 'accessing' }
LazyBenchmark >> repeat: anInteger [

	repeat := anInteger
]

{ #category : 'accessing' }
LazyBenchmark >> reps: anInteger [

	reps := anInteger
]

{ #category : 'accessing' }
LazyBenchmark >> results [
	"{ case. ms per pipeline. ns per source element. sum. reference or nil. ratio or nil } for each case run"

	^ results
]

{ #category : 'running' }
LazyBenchmark >> runOn: aStream [
	"Run every case, print a line for each, and the summary"

	| references column worst floor |
	references := self references.
	column := self isCog
		          ifTrue: [ 1 ]
		          ifFalse: [ 2 ].
	aStream
		nextPutAll: 'VM ';
		nextPutAll: Smalltalk vm version lines first;
		nextPutAll: ' n=';
		print: n;
		nextPutAll: ' reps=';
		print: reps;
		nextPutAll: ' repeat=';
		print: repeat;
		cr;
		flush.
	self cases do: [ :case |
		| measured ms perElement reference ratio |
		measured := self measure: case value first runs: case value second.
		ms := measured first / 1000.0 / case value second.
		perElement := measured first * 1000.0 / case value second / n.
		reference := n = 1000000 ifTrue: [ (references at: case key ifAbsent: [ nil ]) ifNotNil: [ :pair | pair at: column ] ].
		ratio := reference ifNotNil: [ :ref |
			         ((case key beginsWith: 'W1')
				          ifTrue: [ perElement ]
				          ifFalse: [ ms ]) / ref ].
		results add: {
				case key.
				ms.
				perElement.
				measured second.
				reference.
				ratio }.
		aStream
			nextPutAll: 'PIPE ';
			nextPutAll: case key;
			nextPutAll: ' ';
			nextPutAll: (ms printShowingDecimalPlaces: 3);
			nextPutAll: ' ms ';
			nextPutAll: (perElement printShowingDecimalPlaces: 1);
			nextPutAll: ' ns/elt check ';
			print: measured second.
		reference ifNotNil: [
			aStream
				nextPutAll: ' ref ';
				print: reference;
				nextPutAll: ' ratio ';
				nextPutAll: (ratio printShowingDecimalPlaces: 2) ].
		aStream
			cr;
			flush ].
	worst := (results select: [ :each | (each at: 6) notNil and: [ ((each at: 1) includesSubstring: 'pull') or: [ (each at: 1) includesSubstring: 'push' ] ] ])
		         inject: nil
		         into: [ :a :each |
			         (a isNil or: [ (each at: 6) > (a at: 6) ])
				         ifTrue: [ each ]
				         ifFalse: [ a ] ].
	floor := results detect: [ :each | (each at: 1) = 'W1-fused-blocks' ].
	aStream
		nextPutAll: 'LAZY BENCH: ';
		nextPutAll: (self isCog
				 ifTrue: [ 'Cog' ]
				 ifFalse: [ 'StackInterpreter' ]);
		nextPutAll: ' n=';
		print: n.
	worst ifNotNil: [
		aStream
			nextPutAll: ': worst lazy ratio ';
			nextPutAll: ((worst at: 6) printShowingDecimalPlaces: 2);
			nextPutAll: ' (';
			nextPutAll: (worst at: 1);
			nextPutAll: '), floor ratio ';
			nextPutAll: ((floor at: 6) printShowingDecimalPlaces: 2) ].
	aStream
		cr;
		flush
]
