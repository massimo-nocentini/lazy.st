"
I am the cursor of a generate: source: the values of block value: marker until it answers marker, an object of my own (not the chain's end object, which the block never sees).
"
Class {
	#name : 'LazyGenerateCursor',
	#superclass : 'LazyStageCursor',
	#instVars : [
		'block',
		'marker',
		'done'
	],
	#category : 'Lazy-Cursors',
	#package : 'Lazy',
	#tag : 'Cursors'
}

{ #category : 'reading' }
LazyGenerateCursor >> basicNext [

	| each |
	done ifTrue: [ ^ end ].
	(each := block value: marker) == marker ifTrue: [
		done := true.
		^ end ].
	^ each
]

{ #category : 'initialization' }
LazyGenerateCursor >> setBlock: aBlock end: anObject [

	block := aBlock.
	marker := Object new.
	done := false.
	end := anObject
]
