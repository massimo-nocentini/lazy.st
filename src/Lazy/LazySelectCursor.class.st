"
I am the cursor of a select: stage.
"
Class {
	#name : 'LazySelectCursor',
	#superclass : 'LazyStageCursor',
	#instVars : [
		'block'
	],
	#category : 'Lazy-Cursors',
	#package : 'Lazy',
	#tag : 'Cursors'
}

{ #category : 'reading' }
LazySelectCursor >> basicNext [

	| each |
	[
	(each := source basicNext) == end ifTrue: [ ^ end ].
	block value: each ] whileFalse.
	^ each
]

{ #category : 'initialization' }
LazySelectCursor >> setSource: aCursor block: aBlock [

	self setSource: aCursor.
	block := aBlock
]

