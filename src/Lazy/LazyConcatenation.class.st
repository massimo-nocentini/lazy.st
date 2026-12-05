"
I am the source of `LazySequence concat: sequences` and of `seqA , seqB`: the elements of each sequence in turn. Each one is opened when it is reached and closed when it is exhausted, before the next one opens; one that is never reached is never opened.
"
Class {
	#name : 'LazyConcatenation',
	#superclass : 'LazySequence',
	#instVars : [
		'sequences'
	],
	#category : 'Lazy-Sources',
	#package : 'Lazy',
	#tag : 'Sources'
}

{ #category : 'private' }
LazyConcatenation >> newCursorEnd: anObject [

	^ LazyConcatenationCursor new setSequences: sequences end: anObject
]

{ #category : 'printing' }
LazyConcatenation >> printRecipeOn: aStream [

	sequences
		do: [ :each |
			aStream nextPut: $(.
			each printRecipeOn: aStream.
			aStream nextPut: $) ]
		separatedBy: [ aStream nextPutAll: ' , ' ]
]

{ #category : 'private' }
LazyConcatenation >> pushInto: aBlock [

	sequences do: [ :each | each pushInto: aBlock ]
]

{ #category : 'initialization' }
LazyConcatenation >> setSequences: anArray [

	sequences := anArray
]
