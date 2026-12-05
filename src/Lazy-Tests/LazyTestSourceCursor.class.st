"
I am the cursor of a LazyTestSource.
"
Class {
	#name : 'LazyTestSourceCursor',
	#superclass : 'LazyStageCursor',
	#instVars : [
		'owner',
		'index'
	],
	#category : 'Lazy-Tests',
	#package : 'Lazy-Tests'
}

{ #category : 'private' }
LazyTestSourceCursor >> basicClose [

	owner noteClose
]

{ #category : 'reading' }
LazyTestSourceCursor >> basicNext [

	closed ifTrue: [
		owner noteReadAfterClose.
		^ end ].
	index < owner elements size ifFalse: [
		owner noteEnd.
		^ end ].
	index := index + 1.
	^ owner noteNext: (owner elements at: index)
]

{ #category : 'lifecycle' }
LazyTestSourceCursor >> close [

	owner noteCloseCall.
	super close
]

{ #category : 'initialization' }
LazyTestSourceCursor >> setOwner: aSource end: anObject [

	owner := aSource.
	index := 0.
	end := anObject
]
