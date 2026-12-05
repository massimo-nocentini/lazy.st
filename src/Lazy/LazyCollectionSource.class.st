"
I am the source of `aCollection lazy` and `LazySequence on: aCollection`: the elements of the collection in the order of its `do:`, re-iterable. I read the collection at each step and copy nothing, except that a cursor on a collection that is not sequenceable (a Set, a Dictionary: its values) iterates an Array copy made when the cursor opens, and a cursor on an Interval of integers computes its elements by addition (the values of `Interval>>do:`). Changing the collection during an iteration is the caller's business, as with `do:`.
"
Class {
	#name : 'LazyCollectionSource',
	#superclass : 'LazySequence',
	#instVars : [
		'collection'
	],
	#category : 'Lazy-Sources',
	#package : 'Lazy',
	#tag : 'Sources'
}

{ #category : 'private' }
LazyCollectionSource >> newCursorEnd: anObject [

	(LazyIntervalCursor canRead: collection) ifTrue: [ ^ LazyIntervalCursor new setInterval: collection end: anObject ].
	^ LazyIndexCursor new
		  setCollection: (collection isSequenceable
				   ifTrue: [ collection ]
				   ifFalse: [ collection asArray ])
		  end: anObject
]

{ #category : 'printing' }
LazyCollectionSource >> printRecipeOn: aStream [

	aStream
		nextPutAll: (collection printStringLimitedTo: 60);
		nextPutAll: ' lazy'
]

{ #category : 'private' }
LazyCollectionSource >> pushInto: aBlock [

	collection do: aBlock
]

{ #category : 'initialization' }
LazyCollectionSource >> setCollection: aCollection [

	collection := aCollection
]
