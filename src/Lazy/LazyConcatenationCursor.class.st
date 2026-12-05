"
I am the cursor of a concatenation: the cursor of each sequence in turn, opened when it is reached and closed when it is exhausted.
"
Class {
	#name : 'LazyConcatenationCursor',
	#superclass : 'LazyStageCursor',
	#instVars : [
		'sequences',
		'index',
		'current'
	],
	#category : 'Lazy-Cursors',
	#package : 'Lazy',
	#tag : 'Cursors'
}

{ #category : 'private' }
LazyConcatenationCursor >> basicClose [

	current ifNotNil: [ self closeCurrent ]
]

{ #category : 'reading' }
LazyConcatenationCursor >> basicNext [

	| each |
	[
	current ifNotNil: [
		(each := current basicNext) == end ifFalse: [ ^ each ].
		self closeCurrent ].
	index < sequences size ifFalse: [ ^ end ].
	current := (sequences at: (index := index + 1)) newCursorEnd: end ] repeat
]

{ #category : 'private' }
LazyConcatenationCursor >> closeCurrent [

	| cursor |
	cursor := current.
	current := nil.
	cursor close
]

{ #category : 'initialization' }
LazyConcatenationCursor >> setSequences: anArray end: anObject [

	sequences := anArray.
	index := 0.
	end := anObject
]
