"
I am the stage `flatCollect: aBlock`: the elements of the collection or sequence that aBlock answers for each element of my source (`lazy` turns it into a sequence). Each inner sequence is opened when it is reached and closed when it is exhausted, or when my chain closes.
"
Class {
	#name : 'LazyFlatCollect',
	#superclass : 'LazyStage',
	#instVars : [
		'block'
	],
	#category : 'Lazy-Stages',
	#package : 'Lazy',
	#tag : 'Stages'
}

{ #category : 'private' }
LazyFlatCollect >> newCursorEnd: anObject [

	^ LazyFlatCollectCursor new setSource: (source newCursorEnd: anObject) block: block
]

{ #category : 'printing' }
LazyFlatCollect >> printStageOn: aStream [

	aStream nextPutAll: 'flatCollect: '.
	self printBlockOn: aStream
]

{ #category : 'private' }
LazyFlatCollect >> pushInto: aBlock [

	| function |
	function := block.
	source pushInto: [ :each | (function value: each) lazy pushInto: aBlock ]
]

{ #category : 'initialization' }
LazyFlatCollect >> setSource: aSequence block: aBlock [

	source := aSequence.
	block := aBlock
]
