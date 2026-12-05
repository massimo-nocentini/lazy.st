Extension { #name : 'Stream' }

{ #category : '*Lazy' }
Stream >> lazy [
	"A once-only lazy sequence of what I answer to next until I am atEnd (LazySequence fromStream: self)"

	^ LazySequence fromStream: self
]
