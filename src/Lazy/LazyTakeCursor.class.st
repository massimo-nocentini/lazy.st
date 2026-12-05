"
I am the cursor of a take: stage: I close my source as soon as it answers the last element I take, before I answer it; with a count of 0 I have no source.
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

	| each |
	taken < count ifFalse: [ ^ end ].
	(each := source basicNext) == end ifTrue: [
		taken := count.
		^ end ].
	(taken := taken + 1) = count ifTrue: [ source close ].
	^ each
]

{ #category : 'initialization' }
LazyTakeCursor >> setSource: aCursorOrNil count: anInteger end: anObject [

	source := aCursorOrNil.
	count := anInteger.
	taken := 0.
	end := anObject
]
