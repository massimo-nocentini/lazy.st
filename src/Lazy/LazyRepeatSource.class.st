"
I am the source of `LazySequence repeat: anObject` (infinite) and `LazySequence repeat: anObject times: n`.
"
Class {
	#name : 'LazyRepeatSource',
	#superclass : 'LazySequence',
	#instVars : [
		'object',
		'times'
	],
	#category : 'Lazy-Sources',
	#package : 'Lazy',
	#tag : 'Sources'
}

{ #category : 'private' }
LazyRepeatSource >> newCursorEnd: anObject [

	^ LazyRepeatCursor new setObject: object times: times end: anObject
]

{ #category : 'printing' }
LazyRepeatSource >> printRecipeOn: aStream [

	aStream
		nextPutAll: 'LazySequence repeat: ';
		nextPutAll: (object printStringLimitedTo: 40).
	times ifNotNil: [ :n |
		aStream
			nextPutAll: ' times: ';
			print: n ]
]

{ #category : 'private' }
LazyRepeatSource >> pushInto: aBlock [

	times
		ifNil: [ [ aBlock value: object ] repeat ]
		ifNotNil: [ :n | n timesRepeat: [ aBlock value: object ] ]
]

{ #category : 'initialization' }
LazyRepeatSource >> setObject: anObject times: anIntegerOrNil [

	object := anObject.
	times := anIntegerOrNil
]
