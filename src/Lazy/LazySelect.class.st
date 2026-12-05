"
I am the stage `select: aBlock` (the elements of my source for which aBlock answers true) and, rejecting, `reject: aBlock` (those for which it answers false).
"
Class {
	#name : 'LazySelect',
	#superclass : 'LazyStage',
	#instVars : [
		'block',
		'rejecting'
	],
	#category : 'Lazy-Stages',
	#package : 'Lazy',
	#tag : 'Stages'
}

{ #category : 'private' }
LazySelect >> newCursorEnd: anObject [

	^ (rejecting
		   ifTrue: [ LazyRejectCursor ]
		   ifFalse: [ LazySelectCursor ]) new
		  setSource: (source newCursorEnd: anObject)
		  block: block
]

{ #category : 'printing' }
LazySelect >> printStageOn: aStream [

	aStream nextPutAll: (rejecting
			 ifTrue: [ 'reject: ' ]
			 ifFalse: [ 'select: ' ]).
	self printBlockOn: aStream
]

{ #category : 'private' }
LazySelect >> pushInto: aBlock [

	| predicate |
	predicate := block.
	rejecting
		ifTrue: [ source pushInto: [ :each | (predicate value: each) ifFalse: [ aBlock value: each ] ] ]
		ifFalse: [ source pushInto: [ :each | (predicate value: each) ifTrue: [ aBlock value: each ] ] ]
]

{ #category : 'initialization' }
LazySelect >> setSource: aSequence block: aBlock rejecting: aBoolean [

	source := aSequence.
	block := aBlock.
	rejecting := aBoolean
]
