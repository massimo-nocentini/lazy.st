"
I am the source of `LazySequence opening: aBlock` and `LazySequence openingCursor: aBlock`: each terminal (each cursor) evaluates aBlock, which answers a fresh native source, and reads it; so I am re-iterable, and I hold no resource myself.

- `opening:` (kind #batch): aBlock answers a batch source, read through a `LazyBatchCursor` (pull) or batch by batch (push). A batch source understands `nextBatch` (a non-empty sequenceable collection of the next elements, or nil at the end; it signals a failure of the source at the call that would answer the failed element, after the elements before it) and `close` (idempotent), and optionally `canSkipFailed` and `skipFailed` (pass the failed element; see `LazySequence>>skipFailed:do:`). `nextBatch` may wait: an asynchronous producer waits inside it (WebFetch's chunks on the semaphore of their call); I never poll.
- `openingCursor:` (kind #cursor): aBlock answers an object with `next` (nil at the end: nil cannot be an element) and `close`, and optionally `canSkipFailed`/`skipFailed`; read through a `LazyOpenedCursor`.

The source is closed when the chain closes: at the end, on an error, on an early stop (`take:`, `detect:`, ...), on a non-local return and on `Process>>terminate`.
"
Class {
	#name : 'LazyOpeningSource',
	#superclass : 'LazySequence',
	#instVars : [
		'block',
		'kind'
	],
	#category : 'Lazy-Sources',
	#package : 'Lazy',
	#tag : 'Sources'
}

{ #category : 'private' }
LazyOpeningSource >> newCursorEnd: anObject [

	^ kind == #batch
		  ifTrue: [ LazyBatchCursor new setSource: block value end: anObject ]
		  ifFalse: [ LazyOpenedCursor new setSource: block value end: anObject ]
]

{ #category : 'printing' }
LazyOpeningSource >> printRecipeOn: aStream [

	aStream nextPutAll: (kind == #batch
			 ifTrue: [ 'LazySequence opening: [...]' ]
			 ifFalse: [ 'LazySequence openingCursor: [...]' ])
]

{ #category : 'private' }
LazyOpeningSource >> pushInto: aBlock [
	"A batch source pushes batch by batch"

	| cursor |
	kind == #batch ifFalse: [ ^ super pushInto: aBlock ].
	cursor := self newCursorEnd: Object new.
	[ cursor pushBatchesInto: aBlock ] ifCurtailed: [ cursor closeQuietly ].
	cursor close
]

{ #category : 'initialization' }
LazyOpeningSource >> setBlock: aBlock kind: aSymbol [

	block := aBlock.
	kind := aSymbol
]
