"
I am the cursor of a collect: stage.
"
Class {
	#name : 'LazyCollectCursor',
	#superclass : 'LazyStageCursor',
	#instVars : [
		'block'
	],
	#category : 'Lazy-Cursors',
	#package : 'Lazy',
	#tag : 'Cursors'
}

{ #category : 'reading' }
LazyCollectCursor >> basicNext [

	| each |
	(each := source basicNext) == end ifTrue: [ ^ end ].
	^ block value: each
]

{ #category : 'initialization' }
LazyCollectCursor >> setSource: aCursor block: aBlock [

	self setSource: aCursor.
	block := aBlock
]

