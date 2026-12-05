"
I am the stage `tap: aBlock`: the elements of my source, unchanged; aBlock is evaluated with each one as it passes (logging, counting).
"
Class {
	#name : 'LazyTap',
	#superclass : 'LazyStage',
	#instVars : [
		'block'
	],
	#category : 'Lazy-Stages',
	#package : 'Lazy',
	#tag : 'Stages'
}

{ #category : 'private' }
LazyTap >> newCursorEnd: anObject [

	^ LazyTapCursor new setSource: (source newCursorEnd: anObject) block: block
]

{ #category : 'printing' }
LazyTap >> printStageOn: aStream [

	aStream nextPutAll: 'tap: '.
	self printBlockOn: aStream
]

{ #category : 'private' }
LazyTap >> pushInto: aBlock [

	| action |
	action := block.
	source pushInto: [ :each |
		action value: each.
		aBlock value: each ]
]

{ #category : 'initialization' }
LazyTap >> setSource: aSequence block: aBlock [

	source := aSequence.
	block := aBlock
]
