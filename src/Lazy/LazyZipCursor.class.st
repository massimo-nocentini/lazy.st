"
I am the cursor of a zip: stage: my source's next element, then the other sequence's (its cursor opens at my source's first element); the end when either ends. I close my source first, then the other. The one that ended first ended normally, and the errors of its close are signalled; the other one stops early, and the errors of its close are ignored, as on the push path: when the other ends first, my source is closed at once (quietly); when my source ends first (or an error of its close unwinds), the other is closed quietly. Closed before either ended (`LazyCursor>>close`), I signal the error of my source's close, then, when there is none or it is resumed, those of the other's close; an error of my source's close that unwinds closes the other quietly, as above.
"
Class {
	#name : 'LazyZipCursor',
	#superclass : 'LazyStageCursor',
	#instVars : [
		'other',
		'otherCursor',
		'block',
		'sourceEnded'
	],
	#category : 'Lazy-Cursors',
	#package : 'Lazy',
	#tag : 'Cursors'
}

{ #category : 'private' }
LazyZipCursor >> basicClose [

	[ source close ] ifCurtailed: [ otherCursor ifNotNil: [ :cursor | cursor closeQuietly ] ].
	otherCursor ifNotNil: [ :cursor |
		sourceEnded == true
			ifTrue: [ cursor closeQuietly ]
			ifFalse: [ cursor close ] ]
]

{ #category : 'reading' }
LazyZipCursor >> basicNext [

	| mine theirs |
	(mine := source basicNext) == end ifTrue: [
		sourceEnded := true.
		^ end ].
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
