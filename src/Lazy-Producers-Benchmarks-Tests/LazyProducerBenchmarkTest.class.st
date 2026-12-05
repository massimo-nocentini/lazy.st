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
