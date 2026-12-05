"
I am the cursor of a collection source on an ascending Interval of integers (`1 to: n`, `1 to: n by: 3`): its elements by addition up to its last one, without the bounds check and the multiplication of `Interval>>at:`, read once when I open (an Interval does not change). For integers this answers exactly what `Interval>>do:` answers (`start + (index * step)`); a descending Interval, or one of Floats or Fractions, is read by index, as `do:` computes it.
"
Class {
	#name : 'LazyIntervalCursor',
	#superclass : 'LazyStageCursor',
	#instVars : [
		'current',
		'last',
		'step'
	],
	#category : 'Lazy-Cursors',
	#package : 'Lazy',
	#tag : 'Cursors'
}

{ #category : 'testing' }
LazyIntervalCursor class >> canRead: anInterval [
	"Whether I compute the elements of anInterval exactly"

	^ anInterval class == Interval and: [ anInterval isEmpty or: [ anInterval first isInteger and: [ anInterval increment isInteger and: [ anInterval increment > 0 ] ] ] ]
]

{ #category : 'reading' }
LazyIntervalCursor >> basicNext [

	| value |
	(value := current) > last ifTrue: [ ^ end ].
	current := value + step.
	^ value
]

{ #category : 'initialization' }
LazyIntervalCursor >> setInterval: anInterval end: anObject [

	anInterval isEmpty
		ifTrue: [
			current := 1.
			last := 0.
			step := 1 ]
		ifFalse: [
			current := anInterval first.
			last := anInterval last.
			step := anInterval increment ].
	end := anObject
]
