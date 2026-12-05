"
I am the cursor of a withIndexCollect: stage.
"
Class {
	#name : 'LazyWithIndexCollectCursor',
	#superclass : 'LazyStageCursor',
	#instVars : [
		'block',
		'index'
	],
	#category : 'Lazy-Cursors',
	#package : 'Lazy',
	#tag : 'Cursors'
}

{ #category : 'reading' }
LazyWithIndexCollectCursor >> basicNext [

	| each |
	(each := source basicNext) == end ifTrue: [ ^ end ].
	^ block value: each value: (index := index + 1)
]

{ #category : 'initialization' }
LazyWithIndexCollectCursor >> setSource: aCursor block: aBlock [

	self setSource: aCursor.
	block := aBlock.
	index := 0
]

