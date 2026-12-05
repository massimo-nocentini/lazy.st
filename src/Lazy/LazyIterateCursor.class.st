"
I am the cursor of an iterate source: the seed, then the value of the block for the element before, computed when it is asked for.
"
Class {
	#name : 'LazyIterateCursor',
	#superclass : 'LazyStageCursor',
	#instVars : [
		'current',
		'block',
		'started'
	],
	#category : 'Lazy-Cursors',
	#package : 'Lazy',
	#tag : 'Cursors'
}

{ #category : 'reading' }
LazyIterateCursor >> basicNext [

	started ifFalse: [
		started := true.
		^ current ].
	^ current := block value: current
]

{ #category : 'initialization' }
LazyIterateCursor >> setSeed: anObject block: aBlock end: endObject [

	current := anObject.
	block := aBlock.
	started := false.
	end := endObject
]
