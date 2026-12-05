"
I am the cursor of a flatCollect: stage: the cursor of the inner sequence of the current element (opened when it is reached, closed when it is exhausted), then the next element of my source.
"
Class {
	#name : 'LazyFlatCollectCursor',
	#superclass : 'LazyStageCursor',
	#instVars : [
		'block',
		'inner'
	],
	#category : 'Lazy-Cursors',
	#package : 'Lazy',
	#tag : 'Cursors'
}

{ #category : 'reading' }
LazyFlatCollectCursor >> basicNext [

	| each |
	[
	inner ifNotNil: [
		(each := inner basicNext) == end ifFalse: [ ^ each ].
		self closeInner ].
	(each := source basicNext) == end ifTrue: [ ^ end ].
	inner := (block value: each) lazy newCursorEnd: end ] repeat
]

{ #category : 'initialization' }
LazyFlatCollectCursor >> setSource: aCursor block: aBlock [

	self setSource: aCursor.
	block := aBlock
]

{ #category : 'private' }
LazyFlatCollectCursor >> basicClose [

	[ inner ifNotNil: [ self closeInner ] ] ensure: [ source close ]
]

{ #category : 'private' }
LazyFlatCollectCursor >> closeInner [

	| cursor |
	cursor := inner.
	inner := nil.
	cursor close
]
