"
I am the cursor of a collection source: the elements of a sequenceable collection by index, its size read at each step.
"
Class {
	#name : 'LazyIndexCursor',
	#superclass : 'LazyStageCursor',
	#instVars : [
		'collection',
		'index'
	],
	#category : 'Lazy-Cursors',
	#package : 'Lazy',
	#tag : 'Cursors'
}

{ #category : 'reading' }
LazyIndexCursor >> basicNext [

	index < collection size ifFalse: [ ^ end ].
	^ collection at: (index := index + 1)
]

{ #category : 'initialization' }
LazyIndexCursor >> setCollection: aSequenceableCollection end: anObject [

	collection := aSequenceableCollection.
	index := 0.
	end := anObject
]
