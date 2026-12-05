"
I am the cursor of a dropWhile: stage.
"
Class {
	#name : 'LazyDropWhileCursor',
	#superclass : 'LazyStageCursor',
	#instVars : [
		'block',
		'dropping'
	],
	#category : 'Lazy-Cursors',
	#package : 'Lazy',
	#tag : 'Cursors'
}

{ #category : 'reading' }
LazyDropWhileCursor >> basicNext [

	| each |
	dropping ifFalse: [ ^ source basicNext ].
	[
	(each := source basicNext) == end ifTrue: [ ^ end ].
	block value: each ] whileTrue.
	dropping := false.
	^ each
]

{ #category : 'initialization' }
LazyDropWhileCursor >> setSource: aCursor block: aBlock [

	self setSource: aCursor.
	block := aBlock.
	dropping := true
]

