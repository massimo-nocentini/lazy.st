"
I am the stage `withIndexCollect: aBlock`: the values of `aBlock value: each value: index` for the elements of my source, the index from 1.
"
Class {
	#name : 'LazyWithIndexCollect',
	#superclass : 'LazyStage',
	#instVars : [
		'block'
	],
	#category : 'Lazy-Stages',
	#package : 'Lazy',
	#tag : 'Stages'
}

{ #category : 'private' }
LazyWithIndexCollect >> newCursorEnd: anObject [

	^ LazyWithIndexCollectCursor new setSource: (source newCursorEnd: anObject) block: block
]

{ #category : 'printing' }
LazyWithIndexCollect >> printStageOn: aStream [

	aStream nextPutAll: 'withIndexCollect: '.
	self printBlockOn: aStream
]

{ #category : 'private' }
LazyWithIndexCollect >> pushInto: aBlock [

	| function index |
	function := block.
	index := 0.
	source pushInto: [ :each | aBlock value: (function value: each value: (index := index + 1)) ]
]

{ #category : 'initialization' }
LazyWithIndexCollect >> setSource: aSequence block: aBlock [

	source := aSequence.
	block := aBlock
]
