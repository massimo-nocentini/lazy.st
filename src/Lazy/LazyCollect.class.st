"
I am the stage `collect: aBlock`: the values of aBlock for the elements of my source.
"
Class {
	#name : 'LazyCollect',
	#superclass : 'LazyStage',
	#instVars : [
		'block'
	],
	#category : 'Lazy-Stages',
	#package : 'Lazy',
	#tag : 'Stages'
}

{ #category : 'private' }
LazyCollect >> newCursorEnd: anObject [

	^ LazyCollectCursor new setSource: (source newCursorEnd: anObject) block: block
]

{ #category : 'printing' }
LazyCollect >> printStageOn: aStream [

	aStream nextPutAll: 'collect: '.
	self printBlockOn: aStream
]

{ #category : 'private' }
LazyCollect >> pushInto: aBlock [

	| function |
	function := block.
	source pushInto: [ :each | aBlock value: (function value: each) ]
]

{ #category : 'initialization' }
LazyCollect >> setSource: aSequence block: aBlock [

	source := aSequence.
	block := aBlock
]
