"
I am a fake native batch source (made by a LazyFakeBatchSpec): `nextBatch` answers the next elements of my spec, up to the batch size, and nil at the end; when an element's computation fails, the batch ends before it and the failure (a LazyFakeFailure) is signalled at the next `nextBatch` (at once when it would be the first element of a batch), and again at each `nextBatch` until `skipFailed` passes the element. In a session that ended I signal LazyFakeStale. `next` answers my elements one by one (nil at the end) for `openingCursor:`. `close` is idempotent and answers nil to `nextBatch` after it.
"
Class {
	#name : 'LazyFakeBatchSource',
	#superclass : 'Object',
	#instVars : [
		'spec',
		'session',
		'position',
		'pending',
		'closed',
		'sizer',
		'buffer',
		'bufferIndex'
	],
	#category : 'Lazy-Tests',
	#package : 'Lazy-Tests'
}

{ #category : 'testing' }
LazyFakeBatchSource >> canSkipFailed [

	^ spec canSkip
]

{ #category : 'lifecycle' }
LazyFakeBatchSource >> close [

	spec noteCloseCall.
	closed ifTrue: [ ^ self ].
	closed := true.
	spec noteClose
]

{ #category : 'testing' }
LazyFakeBatchSource >> isClosed [

	^ closed
]

{ #category : 'reading' }
LazyFakeBatchSource >> next [
	"The next element, or nil at the end"

	[ buffer notNil and: [ bufferIndex < buffer size ] ] whileFalse: [
		buffer := self nextBatch.
		bufferIndex := 0.
		buffer ifNil: [ ^ nil ] ].
	^ buffer at: (bufferIndex := bufferIndex + 1)
]

{ #category : 'reading' }
LazyFakeBatchSource >> nextBatch [

	| batch limit |
	closed ifTrue: [
		spec noteReadAfterClose.
		^ nil ].
	session == spec session ifFalse: [ ^ LazyFakeStale new signal: 'the session of this source ended' ].
	pending ifNotNil: [ :index | ^ LazyFakeFailure new index: index; signal ].
	position >= spec elements size ifTrue: [ ^ nil ].
	limit := sizer value.
	batch := OrderedCollection new.
	[ batch size < limit and: [ position < spec elements size ] ] whileTrue: [
		(spec failures includes: position + 1) ifTrue: [
			pending := position + 1.
			batch isEmpty ifTrue: [ ^ LazyFakeFailure new index: pending; signal ].
			spec noteBatch: batch.
			^ batch asArray ].
		batch add: (spec elements at: (position := position + 1)) ].
	spec noteBatch: batch.
	^ batch asArray
]

{ #category : 'initialization' }
LazyFakeBatchSource >> setSpec: aSpec session: anObject [

	spec := aSpec.
	session := anObject.
	position := 0.
	closed := false.
	sizer := aSpec newBatchSizer
]

{ #category : 'reading' }
LazyFakeBatchSource >> skipFailed [
	"Pass the failed element"

	pending ifNil: [ ^ self ].
	position := pending.
	pending := nil.
	spec noteSkip
]
