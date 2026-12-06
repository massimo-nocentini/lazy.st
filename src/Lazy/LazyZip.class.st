"
I am the stage `zip: other` (Arrays of two elements) and `zip: other with: aBlock` (the values of aBlock value: mine value: its): my source's elements with those of other at the same place, until the shorter ends. The push path pushes my source and pulls other through a cursor; both paths open other at my source's first element (never when my source is empty), compute my source's element first, then other's, and close my source first, then other.
"
Class {
	#name : 'LazyZip',
	#superclass : 'LazyStage',
	#instVars : [
		'other',
		'block'
	],
	#category : 'Lazy-Stages',
	#package : 'Lazy',
	#tag : 'Stages'
}

{ #category : 'private' }
LazyZip >> newCursorEnd: anObject [

	^ LazyZipCursor new
		  setSource: (source newCursorEnd: anObject)
		  other: other
		  block: block
]

{ #category : 'printing' }
LazyZip >> printStageOn: aStream [

	aStream nextPutAll: 'zip: ('.
	other printRecipeOn: aStream.
	aStream nextPut: $).
	block ifNotNil: [
		aStream nextPutAll: ' with: '.
		self printBlockOn: aStream ]
]

{ #category : 'private' }
LazyZip >> pushInto: aBlock [
	"The cursor on other opens at my source's first element. When other ends first, my source stops early (its push closes it quietly) and the errors of other's close are signalled; when my source ends first, other stops early and is closed quietly"

	| holder |
	holder := Array new: 2.
	[ self push: holder into: aBlock ] ifCurtailed: [ (holder at: 1) ifNotNil: [ :cursor | cursor closeQuietly ] ].
	(holder at: 1) ifNotNil: [ :cursor |
		(holder at: 2) == true
			ifTrue: [ cursor close ]
			ifFalse: [ cursor closeQuietly ] ]
]

{ #category : 'private' }
LazyZip >> push: aHolder into: aBlock [
	"Put the cursor on other into aHolder when it opens, and true after it when it ends"

	| cursor end function |
	function := block.
	source pushInto: [ :each |
		| theirs |
		cursor ifNil: [
			end := Object new.
			aHolder at: 1 put: (cursor := other newCursorEnd: end) ].
		(theirs := cursor basicNext) == end ifTrue: [
			aHolder at: 2 put: true.
			^ self ].
		aBlock value: (function
				 ifNil: [ Array with: each with: theirs ]
				 ifNotNil: [ function value: each value: theirs ]) ]
]

{ #category : 'initialization' }
LazyZip >> setSource: aSequence other: anotherSequence block: aBlockOrNil [

	source := aSequence.
	other := anotherSequence.
	block := aBlockOrNil
]
