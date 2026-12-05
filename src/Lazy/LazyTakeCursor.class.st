"
I am the cursor of a take: stage: I close my source as soon as it answers the last element I take, before I answer it (an early stop: the errors of that close are ignored, as on the push path); with a count of 0 I have no source. A source that ends before or at my count-th pull ended normally: the chain's close at its end closes it and signals the errors of that close, as the push path does.
"
Class {
	#name : 'LazyTakeCursor',
	#superclass : 'LazyStageCursor',
	#instVars : [
		'count',
		'taken'
	],
	#category : 'Lazy-Cursors',
	#package : 'Lazy',
	#tag : 'Cursors'
}

{ #category : 'reading' }
LazyTakeCursor >> basicNext [

	"(this order of the tests is about 30 % faster on Cog than testing for the end first)"

	| each |
	taken < count ifFalse: [ ^ end ].
	taken := taken + 1.
	each := source basicNext.
	taken < count
		ifTrue: [ each == end ifTrue: [ taken := count ] ]
		ifFalse: [ each == end ifFalse: [ source closeQuietly ] ].
	^ each
]

{ #category : 'initialization' }
LazyTakeCursor >> setSource: aCursorOrNil count: anInteger end: anObject [

	source := aCursorOrNil.
	count := anInteger.
	taken := 0.
	end := anObject
]
