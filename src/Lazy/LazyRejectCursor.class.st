"
I am the cursor of a reject: stage.
"
Class {
	#name : 'LazyRejectCursor',
	#superclass : 'LazyStageCursor',
	#instVars : [
		'block'
	],
	#category : 'Lazy-Cursors',
	#package : 'Lazy',
	#tag : 'Cursors'
}

{ #category : 'reading' }
LazyRejectCursor >> basicNext [

	| each |
	[
	(each := source basicNext) == end ifTrue: [ ^ end ].
	block value: each ] whileTrue.
	^ each
]

{ #category : 'initialization' }
LazyRejectCursor >> setSource: aCursor block: aBlock [

	self setSource: aCursor.
	block := aBlock
]

