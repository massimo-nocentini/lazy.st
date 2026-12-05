"
I am the source of `aStream lazy` and `LazySequence fromStream: aStream`: what the stream answers to `next` until it is `atEnd`, read as it is when a terminal opens me. I am once-only: the stream is consumed by reading, so a second terminal signals `LazyAlreadyConsumed` (naming the first one) instead of answering nothing. I do not close the stream: it is the caller's.
"
Class {
	#name : 'LazyStreamSource',
	#superclass : 'LazySequence',
	#instVars : [
		'stream',
		'consumer'
	],
	#category : 'Lazy-Sources',
	#package : 'Lazy',
	#tag : 'Sources'
}

{ #category : 'private' }
LazyStreamSource >> newCursorEnd: anObject [

	self open.
	^ LazyStreamCursor new setStream: stream end: anObject
]

{ #category : 'private' }
LazyStreamSource >> open [
	"Mark me consumed, or signal LazyAlreadyConsumed when I was"

	consumer ifNotNil: [ :name | ^ LazyAlreadyConsumed new sequence: self consumer: name; signal ].
	consumer := LazyAlreadyConsumed terminalIn: thisContext
]

{ #category : 'printing' }
LazyStreamSource >> printRecipeOn: aStream [

	aStream
		nextPutAll: (stream printStringLimitedTo: 60);
		nextPutAll: ' lazy'
]

{ #category : 'private' }
LazyStreamSource >> pushInto: aBlock [

	self open.
	[ stream atEnd ] whileFalse: [ aBlock value: stream next ]
]

{ #category : 'initialization' }
LazyStreamSource >> setStream: aStream [

	stream := aStream
]
