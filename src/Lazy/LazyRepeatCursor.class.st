"
I am the cursor of a repeat source: the object, the times left (nil: forever).
"
Class {
	#name : 'LazyRepeatCursor',
	#superclass : 'LazyStageCursor',
	#instVars : [
		'object',
		'remaining'
	],
	#category : 'Lazy-Cursors',
	#package : 'Lazy',
	#tag : 'Cursors'
}

{ #category : 'reading' }
LazyRepeatCursor >> basicNext [

	remaining ifNil: [ ^ object ].
	remaining = 0 ifTrue: [ ^ end ].
	remaining := remaining - 1.
	^ object
]

{ #category : 'initialization' }
LazyRepeatCursor >> setObject: anObject times: anIntegerOrNil end: endObject [

	object := anObject.
	remaining := anIntegerOrNil.
	end := endObject
]
