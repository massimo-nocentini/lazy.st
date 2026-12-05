"
I am the cursor of a zip: stage: my source's next element, then the other sequence's (its cursor opens at my source's first element); the end when either ends. I close my source first, then the other; when the other ends first, my source is closed at once (an early stop: the errors of that close are ignored, as on the push path).
"
Class {
	#name : 'LazyZipCursor',
	#superclass : 'LazyStageCursor',
	#instVars : [
		'other',
		'otherCursor',
		'block'
	],
	#category : 'Lazy-Cursors',
	#package : 'Lazy',
	#tag : 'Cursors'
}

{ #category : 'private' }
LazyZipCursor >> basicClose [

	[ source close ] ensure: [ otherCursor ifNotNil: [ :cursor | cursor close ] ]
]

{ #category : 'reading' }
LazyZipCursor >> basicNext [

	| mine theirs |
	(mine := source basicNext) == end ifTrue: [ ^ end ].
	otherCursor ifNil: [ otherCursor := other newCursorEnd: end ].
	(theirs := otherCursor basicNext) == end ifTrue: [
		source closeQuietly.
		^ end ].
	^ block
		  ifNil: [ Array with: mine with: theirs ]
		  ifNotNil: [ block value: mine value: theirs ]
]

{ #category : 'initialization' }
LazyZipCursor >> setSource: aCursor other: aSequence block: aBlockOrNil [

	self setSource: aCursor.
	other := aSequence.
	block := aBlockOrNil
]
