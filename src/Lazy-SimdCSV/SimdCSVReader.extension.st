Extension { #name : 'SimdCSVReader' }

{ #category : '*Lazy-SimdCSV' }
SimdCSVReader >> lazy [
	"A once-only lazy sequence of my records from where I am (nextBatch): the first terminal reads them and closes me, a second one signals LazyAlreadyConsumed"

	^ LazySequence fromBatchSource: self
]
