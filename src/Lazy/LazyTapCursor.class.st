"
I am the cursor of a tap: stage.
"
Class {
	#name : 'LazyTapCursor',
	#superclass : 'LazyStageCursor',
	#instVars : [
		'block'
	],
	#category : 'Lazy-Cursors',
	#package : 'Lazy',
	#tag : 'Cursors'
}

{ #category : 'reading' }
LazyTapCursor >> basicNext [

	| each |
	(each := source basicNext) == end ifTrue: [ ^ end ].
	block value: each.
	^ each
]

{ #category : 'initialization' }
LazyTapCursor >> setSource: aCursor block: aBlock [

	self setSource: aCursor.
	block := aBlock
]

