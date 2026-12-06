"
I am a pull cursor on a lazy sequence (`aSequence cursor`): I read a fresh chain one element at a time.

- `next` answers the next element, or nil at the end (as a ReadStream); `nextIfEnd: aBlock` answers the value of aBlock at the end, so that nil can be an element.
- `atEnd` and `peek` compute the next element ahead and keep it for `next`: its side effects (the blocks of the stages) happen before the caller consumes the current one. `nextIfEnd:` loops do not look ahead.
- `next: n` answers an Array of at most n elements; `do: aBlock` evaluates aBlock with the rest and closes me, also when aBlock signals an error, returns from its method or the process is terminated; `upToEnd` answers an Array of the rest and closes me.
- At the end I close the chain myself. `close` closes it earlier (idempotent); after it, I am at my end and `next` answers nil. I never reopen.

I belong to the caller: a cursor that is dropped before its end keeps what its source opened until it is collected (the native producers' finalizers reclaim it late). An error signalled by `next` does not close me: the caller may handle it and read on, or close me. I belong to one process at a time.
"
Class {
	#name : 'LazyCursor',
	#superclass : 'Object',
	#instVars : [
		'chain',
		'end',
		'peeked',
		'hasPeeked',
		'finished'
	],
	#category : 'Lazy-Cursors',
	#package : 'Lazy',
	#tag : 'Cursors'
}

{ #category : 'instance creation' }
LazyCursor class >> on: aSequence [
	"A cursor on a fresh chain of aSequence"

	^ self new setChain: (aSequence newCursorEnd: Object new)
]

{ #category : 'testing' }
LazyCursor >> atEnd [
	"Whether no element follows (computes the next one ahead when needed)"

	hasPeeked ifTrue: [ ^ false ].
	finished ifTrue: [ ^ true ].
	(peeked := self basicNext) == end ifTrue: [
		peeked := nil.
		^ true ].
	hasPeeked := true.
	^ false
]

{ #category : 'private' }
LazyCursor >> basicNext [
	"The next element, or end; at the end, close the chain (its close errors are signalled)"

	| each |
	hasPeeked ifTrue: [
		hasPeeked := false.
		each := peeked.
		peeked := nil.
		^ each ].
	finished ifTrue: [ ^ end ].
	(each := chain basicNext) == end ifTrue: [
		finished := true.
		chain close ].
	^ each
]

{ #category : 'lifecycle' }
LazyCursor >> close [
	"Close the chain (idempotent): I am at my end"

	finished := true.
	hasPeeked := false.
	peeked := nil.
	chain close
]

{ #category : 'private' }
LazyCursor >> closeQuietly [

	[ self close ]
		on: Error
		do: [ :error | error return: nil ]
]

{ #category : 'enumerating' }
LazyCursor >> do: aBlock [
	"Evaluate aBlock with each of the remaining elements, then close me, also when the stack unwinds (basicNext, inlined when nothing was peeked: aBlock may peek)"

	| each |
	[
	[
	(hasPeeked or: [ finished ])
		ifTrue: [ (each := self basicNext) ~~ end ]
		ifFalse: [
			(each := chain basicNext) == end
				ifTrue: [
					finished := true.
					chain close.
					false ]
				ifFalse: [ true ] ] ] whileTrue: [ aBlock value: each ] ]
		ifCurtailed: [ self closeQuietly ].
	self close
]

{ #category : 'initialization' }
LazyCursor >> initialize [

	super initialize.
	hasPeeked := false.
	finished := false
]

{ #category : 'testing' }
LazyCursor >> isClosed [
	"Whether my chain is closed (after my end, or close)"

	^ chain isClosed
]

{ #category : 'reading' }
LazyCursor >> next [
	"The next element, or nil at the end (basicNext, inlined when nothing was peeked)"

	| each |
	(hasPeeked or: [ finished ]) ifTrue: [
		(each := self basicNext) == end ifTrue: [ ^ nil ].
		^ each ].
	each := chain basicNext.
	each == end ifTrue: [
		finished := true.
		chain close.
		^ nil ].
	^ each
]

{ #category : 'reading' }
LazyCursor >> next: anInteger [
	"An Array of the next anInteger elements, fewer at the end"

	| stream each |
	(anInteger isInteger and: [ anInteger >= 0 ]) ifFalse: [
		^ LazyError signal: 'next: needs an integer >= 0, not ' , anInteger printString ].
	stream := WriteStream on: (Array new: (anInteger min: 1024 max: 0)).
	anInteger timesRepeat: [
		(each := self basicNext) == end ifTrue: [ ^ stream contents ].
		stream nextPut: each ].
	^ stream contents
]

{ #category : 'reading' }
LazyCursor >> nextIfEnd: aBlock [
	"The next element, or the value of aBlock at the end (basicNext, inlined when nothing was peeked)"

	| each |
	(hasPeeked or: [ finished ]) ifTrue: [
		(each := self basicNext) == end ifTrue: [ ^ aBlock value ].
		^ each ].
	each := chain basicNext.
	each == end ifTrue: [
		finished := true.
		chain close.
		^ aBlock value ].
	^ each
]

{ #category : 'reading' }
LazyCursor >> peek [
	"The next element without consuming it (computed ahead), or nil at the end"

	^ self atEnd
		  ifTrue: [ nil ]
		  ifFalse: [ peeked ]
]

{ #category : 'printing' }
LazyCursor >> printOn: aStream [

	aStream nextPutAll: 'a LazyCursor'.
	finished ifTrue: [ aStream nextPutAll: ' (at end)' ]
]

{ #category : 'initialization' }
LazyCursor >> setChain: aCursor [

	chain := aCursor.
	end := aCursor end
]

{ #category : 'reading' }
LazyCursor >> upToEnd [
	"An Array of the remaining elements; then I am closed"

	| stream |
	stream := WriteStream on: (Array new: 16).
	self do: [ :each | stream nextPut: each ].
	^ stream contents
]
