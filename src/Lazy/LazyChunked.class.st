"
I am the stage `chunked: n`: Arrays of n consecutive elements of my source, the last one with the rest (never empty). When my source ends, it is closed before the last, shorter Array goes downstream.
"
Class {
	#name : 'LazyChunked',
	#superclass : 'LazyStage',
	#instVars : [
		'size'
	],
	#category : 'Lazy-Stages',
	#package : 'Lazy',
	#tag : 'Stages'
}

{ #category : 'private' }
LazyChunked >> newCursorEnd: anObject [

	^ LazyChunkedCursor new setSource: (source newCursorEnd: anObject) size: size
]

{ #category : 'printing' }
LazyChunked >> printStageOn: aStream [

	aStream
		nextPutAll: 'chunked: ';
		print: size
]

{ #category : 'private' }
LazyChunked >> pushInto: aBlock [

	| chunk filled length |
	length := size.
	chunk := Array new: length.
	filled := 0.
	source pushInto: [ :each |
		chunk at: (filled := filled + 1) put: each.
		filled = length ifTrue: [
			| full |
			full := chunk.
			chunk := Array new: length.
			filled := 0.
			aBlock value: full ] ].
	filled > 0 ifTrue: [ aBlock value: (chunk copyFrom: 1 to: filled) ]
]

{ #category : 'initialization' }
LazyChunked >> setSource: aSequence size: anInteger [

	source := aSequence.
	size := anInteger
]
