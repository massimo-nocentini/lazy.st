"
I am the source of `LazySequence fromBatchSource: aBatchSource` and `LazySequence fromCursor: anObject`: a native source that exists already (an open `SQLiteCursor`, a `SimdCSVReader`: their `lazy`), read from where it is by the first terminal that opens me, through a `LazyBatchCursor` or a `LazyOpenedCursor` as for `opening:` and `openingCursor:`. I am once-only: reading consumes the source, and the chain closes it when it ends (at the end, on an error, on an early stop, on a non-local return, on `Process>>terminate`), so a second terminal signals `LazyAlreadyConsumed` (naming the first one) instead of answering what the first one left.
"
Class {
	#name : 'LazyOnceOnlySource',
	#superclass : 'LazyOpeningSource',
	#instVars : [
		'source',
		'opened',
		'consumer'
	],
	#category : 'Lazy-Sources',
	#package : 'Lazy',
	#tag : 'Sources'
}

{ #category : 'private' }
LazyOnceOnlySource >> newCursorEnd: anObject [

	self open.
	^ super newCursorEnd: anObject
]

{ #category : 'private' }
LazyOnceOnlySource >> open [
	"Mark me consumed, or signal LazyAlreadyConsumed when I was"

	opened ifTrue: [ ^ LazyAlreadyConsumed new sequence: self consumer: consumer; signal ].
	opened := true.
	consumer := LazyAlreadyConsumed terminalIn: thisContext
]

{ #category : 'printing' }
LazyOnceOnlySource >> printRecipeOn: aStream [

	aStream
		nextPutAll: (source printStringLimitedTo: 60);
		nextPutAll: ' lazy'
]

{ #category : 'initialization' }
LazyOnceOnlySource >> setSource: anObject kind: aSymbol [

	source := anObject.
	opened := false.
	self setBlock: [ source ] kind: aSymbol
]
