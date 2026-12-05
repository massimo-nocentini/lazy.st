Extension { #name : 'Collection' }

{ #category : '*Lazy' }
Collection >> lazy [
	"A lazy sequence of my elements (LazySequence on: self): re-iterable, read at each step"

	^ LazySequence on: self
]
