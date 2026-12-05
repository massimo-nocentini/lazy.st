"
I am a link of the pull chain that a lazy sequence opens (`newCursorEnd:`): `basicNext` answers the next element, or the chain's end object (an object made when the chain opens, compared with ==, so nil can be an element and the end object of a chain is never an element of another); `close` releases what I opened and closes my source, once (it is idempotent). The public cursor is `LazyCursor`, which never answers the end object.

A subclass for a source of its own implements `basicNext` (and `basicClose` when it holds a resource); a stage's cursor has a source, the cursor of the stage before it.
"
Class {
	#name : 'LazyStageCursor',
	#superclass : 'Object',
	#instVars : [
		'source',
		'end',
		'closed'
	],
	#category : 'Lazy-Cursors',
	#package : 'Lazy',
	#tag : 'Cursors'
}

{ #category : 'private' }
LazyStageCursor >> basicClose [
	"Release what I opened; by default, close my source"

	source ifNotNil: [ :cursor | cursor close ]
]

{ #category : 'reading' }
LazyStageCursor >> basicNext [
	"The next element, or end"

	^ self subclassResponsibility
]

{ #category : 'lifecycle' }
LazyStageCursor >> close [
	"Release what I opened, once"

	closed ifTrue: [ ^ self ].
	closed := true.
	self basicClose
]

{ #category : 'lifecycle' }
LazyStageCursor >> closeQuietly [
	"Close, ignoring the errors of the close (while the stack unwinds for another reason)"

	[ self close ]
		on: Error
		do: [ :error | error return: nil ]
]

{ #category : 'accessing' }
LazyStageCursor >> end [
	"The object that basicNext answers at the end"

	^ end
]

{ #category : 'private' }
LazyStageCursor >> skipFailure: anError above: aContext [
	"Handle anError, signalled by my source (which can skip its failures) while aContext (one of my methods) fetched from it: when a skipFailed: stage of my chain covers anError, evaluate its block, make the source pass the failed element and fetch again (retry the fetch); else pass anError on, unchanged"

	| skipper |
	skipper := self skipperFor: anError above: aContext.
	skipper ifNil: [ ^ anError pass ].
	skipper noteSkipped: anError.
	source skipFailed.
	^ anError retry
]

{ #category : 'private' }
LazyStageCursor >> skipperFor: anError above: aContext [
	"The LazySkipFailedCursor that skips anError, among the cursors that called aContext: the search follows the senders while they are methods of cursors (the pull chain of my sequence), so that a skipFailed: stage never covers a source read by a pipeline that a block runs; nil when there is none"

	| context receiver |
	context := aContext sender.
	[ context notNil and: [ context isBlockContext not and: [ (receiver := context receiver) isKindOf: LazyStageCursor ] ] ] whileTrue: [
		((receiver isKindOf: LazySkipFailedCursor) and: [ receiver handles: anError ]) ifTrue: [ ^ receiver ].
		context := context sender ].
	^ nil
]

{ #category : 'initialization' }
LazyStageCursor >> initialize [

	super initialize.
	closed := false
]

{ #category : 'testing' }
LazyStageCursor >> isClosed [

	^ closed
]

{ #category : 'initialization' }
LazyStageCursor >> setEnd: anObject [

	end := anObject
]

{ #category : 'initialization' }
LazyStageCursor >> setSource: aCursor [

	source := aCursor.
	end := aCursor end
]
