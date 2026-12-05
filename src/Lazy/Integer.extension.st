Extension { #name : 'Integer' }

{ #category : '*Lazy' }
Integer >> lazyFrom [
	"The infinite lazy sequence self, self + 1, ... (LazySequence from: self)"

	^ LazySequence from: self
]
