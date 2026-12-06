"
I test the measuring parts of `LazyProducerBenchmark` that its gate depends on, without databases or CSV: what `time:on:` divides by, and (`memoryOf:`, T4) what the gate judges of memory.
"
Class {
	#name : 'LazyProducerBenchmarkTest',
	#superclass : 'TestCase',
	#category : 'Lazy-Producers-Benchmarks-Tests',
	#package : 'Lazy-Producers-Benchmarks-Tests'
}

{ #category : 'tests' }
LazyProducerBenchmarkTest >> testTimeDividesByTheRowsRead [
	"The ns/row of a case is its time over the rows that one run reads (2000 for an early stop of take: 1000 after a select: of one row in two), not over the rows of the data"

	| bench result |
	bench := LazyProducerBenchmark new.
	bench rows: 1000000; reps: 1.
	bench time: { { 'early'. 1. 2000. [ (Delay forMilliseconds: 2) wait. 2000 ] } } on: (WriteStream on: String new).
	result := bench results first.
	self assert: result first equals: 'early'.
	self assert: result second >= 2.
	self assert: ((result third - (result second * 1000000 / 2000)) abs) < (result third / 1000000).
	self assert: result fourth equals: 2000
]

{ #category : 'tests' }
LazyProducerBenchmarkTest >> testMemoryOfSeesWhatARunRetains [
	"memoryOf: answers, third, the used old space that a run leaves reachable after a full GC: a run that keeps 24 bytes or more a row for 100,000 rows retains megabytes, while the heap, whose free old space absorbs them, need not grow; a run that makes only garbage retains next to nothing"

	| bench keep retaining garbage |
	bench := LazyProducerBenchmark new.
	keep := OrderedCollection new.
	retaining := bench memoryOf: [ 100000 timesRepeat: [ keep add: (Array new: 2) ] ].
	self assert: retaining size equals: 4.
	self assert: (retaining third between: 2400000 and: 8000000).
	keep := nil.
	garbage := bench memoryOf: [ | sum | sum := 0. 100000 timesRepeat: [ sum := sum + (Array new: 2) size ]. sum ].
	self assert: garbage third < 65536
]

{ #category : 'tests' }
LazyProducerBenchmarkTest >> testT4JudgesUsedSpaceDuringTheRun [
	"T4 judges the growth of the used old space during the run (memoryOf:'s second): 70,000 bytes more at ten times the rows fail (more than 1.2 times and 64 KiB), 60,000 pass; a negative growth at a tenth counts as 0; a full GC during the run fails; and, apart, more than 64 KiB retained after the run fails"

	| gate |
	gate := [ :large :small |
	        | bench memory stream |
	        bench := LazyProducerBenchmark new.
	        bench rows: 1000.
	        memory := bench instVarNamed: #memory.
	        memory at: 'P1-lazy' -> 1000 put: large.
	        memory at: 'P1-lazy' -> 100 put: small.
	        stream := WriteStream on: String new.
	        bench gateOn: stream.
	        stream contents lines detect: [ :line | line beginsWith: 'GATE T4 P1' ] ].
	self
		assert: (gate value: #( 0 70000 0 0 ) value: #( 0 0 0 0 ))
		equals: 'GATE T4 P1 used +70000 at 1000, +0 at 100 (<= 1.2x, or 64 KiB more), 0 full GCs, retained 0 (<= 64 KiB): FAIL'.
	self
		assert: (gate value: #( 0 60000 0 0 ) value: #( 0 0 0 0 ))
		equals: 'GATE T4 P1 used +60000 at 1000, +0 at 100 (<= 1.2x, or 64 KiB more), 0 full GCs, retained 0 (<= 64 KiB): PASS'.
	self
		assert: (gate value: #( 0 60000 0 0 ) value: #( 0 -100000 0 0 ))
		equals: 'GATE T4 P1 used +60000 at 1000, -100000 at 100 (<= 1.2x, or 64 KiB more), 0 full GCs, retained 0 (<= 64 KiB): PASS'.
	self
		assert: (gate value: #( 0 -184 -16 0 ) value: #( 0 0 0 0 ))
		equals: 'GATE T4 P1 used -184 at 1000, +0 at 100 (<= 1.2x, or 64 KiB more), 0 full GCs, retained -16 (<= 64 KiB): PASS'.
	self assert: ((gate value: #( 0 600000 0 0 ) value: #( 0 500000 0 0 )) endsWith: 'PASS').
	self assert: ((gate value: #( 0 700000 0 0 ) value: #( 0 500000 0 0 )) endsWith: 'FAIL').
	self assert: ((gate value: #( 0 0 0 1 ) value: #( 0 0 0 0 )) endsWith: 'FAIL').
	self assert: ((gate value: #( 0 0 70000 0 ) value: #( 0 0 0 0 )) endsWith: 'FAIL')
]

{ #category : 'tests' }
LazyProducerBenchmarkTest >> testT4FailsABufferingPipeline [
	"A lazy pipeline that keeps every element until its end (its select: block adds them to a collection, dropped after the run) retains nothing after the run, and passed the T4 that judged the retained space; it fails the T4 of the used old space during the run. The same pipeline without the buffer passes"

	| bench run |
	bench := LazyProducerBenchmark new.
	run := [ :n :buffering |
	       bench memoryOf: [
		       | buffer |
		       buffer := OrderedCollection new.
		       (((1 to: n) lazy collect: [ :x | Array with: x ]) select: [ :each |
			        buffering ifTrue: [ buffer add: each ].
			        true ]) inject: 0 into: [ :sum :each | sum + 1 ] ] ].
	self deny: (bench t4Large: (run value: 1000000 value: true) small: (run value: 100000 value: true)).
	self assert: (bench t4Large: (run value: 1000000 value: false) small: (run value: 100000 value: false))
]
