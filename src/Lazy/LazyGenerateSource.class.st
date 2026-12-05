"
I am the source of `LazySequence generate: aBlock`: the values of `aBlock value: end` until aBlock answers end, an object made for each iteration (so it is never one of the elements of another chain). I am re-iterable when aBlock computes from nothing that it changes.
"
Class {
	#name : 'LazyGenerateSource',
	#superclass : 'LazySequence',
	#instVars : [
		'block'
	],
	#category : 'Lazy-Sources',
	#package : 'Lazy',
	#tag : 'Sources'
}

{ #category : 'private' }
LazyGenerateSource >> newCursorEnd: anObject [

	^ LazyGenerateCursor new setBlock: block end: anObject
]

{ #category : 'printing' }
LazyGenerateSource >> printRecipeOn: aStream [

	aStream nextPutAll: 'LazySequence generate: [...]'
]

{ #category : 'private' }
LazyGenerateSource >> pushInto: aBlock [

	| end each |
	end := Object new.
	[ (each := block value: end) == end ] whileFalse: [ aBlock value: each ]
]

{ #category : 'initialization' }
LazyGenerateSource >> setBlock: aBlock [

	block := aBlock
]
