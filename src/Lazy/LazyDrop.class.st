"
I am the stage `drop: n`: the elements of my source after the first n.
"
Class {
	#name : 'LazyDrop',
	#superclass : 'LazyStage',
	#instVars : [
		'count'
	],
	#category : 'Lazy-Stages',
	#package : 'Lazy',
	#tag : 'Stages'
}

{ #category : 'private' }
LazyDrop >> newCursorEnd: anObject [

	^ LazyDropCursor new setSource: (source newCursorEnd: anObject) count: count
]

{ #category : 'printing' }
LazyDrop >> printStageOn: aStream [

	aStream
		nextPutAll: 'drop: ';
		print: count
]

{ #category : 'private' }
LazyDrop >> pushInto: aBlock [

	| dropped limit |
	dropped := 0.
	limit := count.
	source pushInto: [ :each |
		dropped < limit
			ifTrue: [ dropped := dropped + 1 ]
			ifFalse: [ aBlock value: each ] ]
]

{ #category : 'initialization' }
LazyDrop >> setSource: aSequence count: anInteger [

	source := aSequence.
	count := anInteger
]
