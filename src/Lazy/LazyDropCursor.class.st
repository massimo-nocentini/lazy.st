"
I am the cursor of a drop: stage.
"
Class {
	#name : 'LazyDropCursor',
	#superclass : 'LazyStageCursor',
	#instVars : [
		'count'
	],
	#category : 'Lazy-Cursors',
	#package : 'Lazy',
	#tag : 'Cursors'
}

{ #category : 'reading' }
LazyDropCursor >> basicNext [

	[ count > 0 ] whileTrue: [
		source basicNext == end ifTrue: [
			count := 0.
			^ end ].
		count := count - 1 ].
	^ source basicNext
]

{ #category : 'initialization' }
LazyDropCursor >> setSource: aCursor count: anInteger [

	self setSource: aCursor.
	count := anInteger
]
