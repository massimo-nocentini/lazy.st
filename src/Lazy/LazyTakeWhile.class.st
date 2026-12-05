"
I am the stage `takeWhile: aBlock`: the elements of my source up to the first one for which aBlock answers false, which is not answered; my source is closed then.
"
Class {
	#name : 'LazyTakeWhile',
	#superclass : 'LazyStage',
	#instVars : [
		'block'
	],
	#category : 'Lazy-Stages',
	#package : 'Lazy',
	#tag : 'Stages'
}

{ #category : 'private' }
LazyTakeWhile >> newCursorEnd: anObject [

	^ LazyTakeWhileCursor new setSource: (source newCursorEnd: anObject) block: block
]

{ #category : 'printing' }
LazyTakeWhile >> printStageOn: aStream [

	aStream nextPutAll: 'takeWhile: '.
	self printBlockOn: aStream
]

{ #category : 'private' }
LazyTakeWhile >> pushInto: aBlock [

	| predicate |
	predicate := block.
	source pushInto: [ :each |
		(predicate value: each) ifFalse: [ ^ self ].
		aBlock value: each ]
]

{ #category : 'initialization' }
LazyTakeWhile >> setSource: aSequence block: aBlock [

	source := aSequence.
	block := aBlock
]
