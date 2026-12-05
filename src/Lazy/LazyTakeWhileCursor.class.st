"
I am the cursor of a takeWhile: stage: at the first element for which the block answers false, I close my source and answer the end.
"
Class {
	#name : 'LazyTakeWhileCursor',
	#superclass : 'LazyStageCursor',
	#instVars : [
		'block',
		'done'
	],
	#category : 'Lazy-Cursors',
	#package : 'Lazy',
	#tag : 'Cursors'
}

{ #category : 'reading' }
LazyTakeWhileCursor >> basicNext [

	| each |
	done ifTrue: [ ^ end ].
	(each := source basicNext) == end ifTrue: [ ^ end ].
	(block value: each) ifFalse: [
		done := true.
		source close.
		^ end ].
	^ each
]

{ #category : 'initialization' }
LazyTakeWhileCursor >> setSource: aCursor block: aBlock [

	self setSource: aCursor.
	block := aBlock.
	done := false
]

