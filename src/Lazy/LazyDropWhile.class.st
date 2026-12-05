"
I am the stage `dropWhile: aBlock`: the elements of my source from the first one for which aBlock answers false; aBlock is not evaluated after that.
"
Class {
	#name : 'LazyDropWhile',
	#superclass : 'LazyStage',
	#instVars : [
		'block'
	],
	#category : 'Lazy-Stages',
	#package : 'Lazy',
	#tag : 'Stages'
}

{ #category : 'private' }
LazyDropWhile >> newCursorEnd: anObject [

	^ LazyDropWhileCursor new setSource: (source newCursorEnd: anObject) block: block
]

{ #category : 'printing' }
LazyDropWhile >> printStageOn: aStream [

	aStream nextPutAll: 'dropWhile: '.
	self printBlockOn: aStream
]

{ #category : 'private' }
LazyDropWhile >> pushInto: aBlock [

	| predicate dropping |
	predicate := block.
	dropping := true.
	source pushInto: [ :each |
		dropping
			ifTrue: [
				(predicate value: each) ifFalse: [
					dropping := false.
					aBlock value: each ] ]
			ifFalse: [ aBlock value: each ] ]
]

{ #category : 'initialization' }
LazyDropWhile >> setSource: aSequence block: aBlock [

	source := aSequence.
	block := aBlock
]
