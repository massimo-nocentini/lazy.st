"
I describe the fake native sources of the batch tests and count what happens to them: the elements, the batch size (fixed, or a LazyGrowth), the elements whose computation fails (`failAt:`), whether a failure can be skipped (`canSkip:`), whether `close` signals (`closeError:`), and a session that `restart` ends (the sources opened before then fail at their next batch, as a native handle after an image restart). `open` answers a fresh LazyFakeBatchSource; `sequence` is `LazySequence opening: [ self open ]` and `cursorSequence` is `LazySequence openingCursor: [ self open ]`.
"
Class {
	#name : 'LazyFakeBatchSpec',
	#superclass : 'Object',
	#instVars : [
		'elements',
		'batchSize',
		'growth',
		'failures',
		'canSkip',
		'closeError',
		'session',
		'opens',
		'closes',
		'closeCalls',
		'readsAfterClose',
		'skips',
		'batchSizes'
	],
	#category : 'Lazy-Tests',
	#package : 'Lazy-Tests'
}

{ #category : 'instance creation' }
LazyFakeBatchSpec class >> on: anArray [

	^ self new setElements: anArray
]

{ #category : 'instance creation' }
LazyFakeBatchSpec class >> on: anArray batchSize: anInteger [

	^ (self on: anArray) batchSize: anInteger
]

{ #category : 'accessing' }
LazyFakeBatchSpec >> batchSize: anInteger [

	batchSize := anInteger
]

{ #category : 'accessing' }
LazyFakeBatchSpec >> batchSizes [
	"The sizes of the batches that the sources answered, in order"

	^ batchSizes
]

{ #category : 'accessing' }
LazyFakeBatchSpec >> canSkip [

	^ canSkip
]

{ #category : 'accessing' }
LazyFakeBatchSpec >> canSkip: aBoolean [

	canSkip := aBoolean
]

{ #category : 'accessing' }
LazyFakeBatchSpec >> closeCalls [

	^ closeCalls
]

{ #category : 'accessing' }
LazyFakeBatchSpec >> closeError [

	^ closeError
]

{ #category : 'accessing' }
LazyFakeBatchSpec >> closeError: anErrorClass [

	closeError := anErrorClass
]

{ #category : 'accessing' }
LazyFakeBatchSpec >> closes [

	^ closes
]

{ #category : 'sequences' }
LazyFakeBatchSpec >> cursorSequence [

	^ LazySequence openingCursor: [ self open ]
]

{ #category : 'accessing' }
LazyFakeBatchSpec >> elements [

	^ elements
]

{ #category : 'accessing' }
LazyFakeBatchSpec >> failAt: anInteger [

	failures add: anInteger
]

{ #category : 'accessing' }
LazyFakeBatchSpec >> failures [

	^ failures
]

{ #category : 'accessing' }
LazyFakeBatchSpec >> growth: aLazyGrowth [

	growth := aLazyGrowth
]

{ #category : 'testing' }
LazyFakeBatchSpec >> isReleased [
	"Whether every source opened was closed, once, and none was read after its close"

	^ opens > 0 and: [ closes = opens and: [ readsAfterClose = 0 ] ]
]

{ #category : 'accessing' }
LazyFakeBatchSpec >> newBatchSizer [
	"A block answering the size of each next batch of one source"

	| sizes |
	growth ifNil: [ ^ [ batchSize ] ].
	sizes := growth copy reset.
	^ [ sizes next ]
]

{ #category : 'private' }
LazyFakeBatchSpec >> noteBatch: anArray [

	batchSizes add: anArray size
]

{ #category : 'private' }
LazyFakeBatchSpec >> noteClose [

	closes := closes + 1.
	closeError ifNotNil: [ :class | class new signal: 'close failed' ]
]

{ #category : 'private' }
LazyFakeBatchSpec >> noteCloseCall [

	closeCalls := closeCalls + 1
]

{ #category : 'private' }
LazyFakeBatchSpec >> noteReadAfterClose [

	readsAfterClose := readsAfterClose + 1
]

{ #category : 'private' }
LazyFakeBatchSpec >> noteSkip [

	skips := skips + 1
]

{ #category : 'opening' }
LazyFakeBatchSpec >> open [
	"A fresh source of my elements, in the current session"

	opens := opens + 1.
	^ LazyFakeBatchSource new setSpec: self session: session
]

{ #category : 'accessing' }
LazyFakeBatchSpec >> opens [

	^ opens
]

{ #category : 'accessing' }
LazyFakeBatchSpec >> readsAfterClose [

	^ readsAfterClose
]

{ #category : 'opening' }
LazyFakeBatchSpec >> restart [
	"End the session: the sources opened before fail at their next batch"

	session := Object new
]

{ #category : 'sequences' }
LazyFakeBatchSpec >> sequence [

	^ LazySequence opening: [ self open ]
]

{ #category : 'accessing' }
LazyFakeBatchSpec >> session [

	^ session
]

{ #category : 'initialization' }
LazyFakeBatchSpec >> setElements: anArray [

	elements := anArray.
	batchSize := 3.
	failures := Set new.
	canSkip := true.
	session := Object new.
	opens := 0.
	closes := 0.
	closeCalls := 0.
	readsAfterClose := 0.
	skips := 0.
	batchSizes := OrderedCollection new
]

{ #category : 'accessing' }
LazyFakeBatchSpec >> skips [

	^ skips
]
