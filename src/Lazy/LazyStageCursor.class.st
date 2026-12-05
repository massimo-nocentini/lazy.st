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
