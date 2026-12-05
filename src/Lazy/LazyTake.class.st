"
I am the stage `take: n`: the first n elements of my source. My source is closed as soon as the n-th element is computed, before it goes downstream, and is never opened when n is 0.
"
Class {
	#name : 'LazyTake',
	#superclass : 'LazyStage',
	#instVars : [
		'count'
	],
	#category : 'Lazy-Stages',
	#package : 'Lazy',
	#tag : 'Stages'
}

{ #category : 'private' }
LazyTake >> newCursorEnd: anObject [

	^ LazyTakeCursor new
		  setSource: (count = 0 ifFalse: [ source newCursorEnd: anObject ])
		  count: count
		  end: anObject
]

{ #category : 'printing' }
LazyTake >> printStageOn: aStream [

	aStream
		nextPutAll: 'take: ';
		print: count
]

{ #category : 'private' }
LazyTake >> pushInto: aBlock [
	"The last element leaves the source's push by a return, which closes the source, before it goes to aBlock"

	count = 0 ifTrue: [ ^ self ].
	(self pushAllButLastInto: aBlock) ifNotNil: [ :last | aBlock value: last first ]
]

{ #category : 'private' }
LazyTake >> pushAllButLastInto: aBlock [
	"Push the first count - 1 elements into aBlock; answer an Array with the count-th one, or nil when the source ends before it"

	| taken limit |
	taken := 0.
	limit := count.
	source pushInto: [ :each |
		taken := taken + 1.
		taken < limit ifFalse: [ ^ Array with: each ].
		aBlock value: each ].
	^ nil
]

{ #category : 'initialization' }
LazyTake >> setSource: aSequence count: anInteger [

	source := aSequence.
	count := anInteger
]
