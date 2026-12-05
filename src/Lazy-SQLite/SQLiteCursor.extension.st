Extension { #name : 'SQLiteCursor' }

{ #category : '*Lazy-SQLite' }
SQLiteCursor >> lazy [
	"A once-only lazy sequence of my rows from where I am (nextBatch): the first terminal reads them and closes me, a second one signals LazyAlreadyConsumed"

	^ LazySequence fromBatchSource: self
]
