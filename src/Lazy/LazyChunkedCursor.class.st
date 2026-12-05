"
I am the cursor of a chunked: stage: an Array of the next size elements; when my source ends, I close it before I answer the last, shorter Array.
"
Class {
	#name : 'LazyChunkedCursor',
	#superclass : 'LazyStageCursor',
	#instVars : [
		'size',
		'done'
	],
	#category : 'Lazy-Cursors',
	#package : 'Lazy',
	#tag : 'Cursors'
}

{ #category : 'reading' }
LazyChunkedCursor >> basicNext [

	| chunk filled each |
	done ifTrue: [ ^ end ].
	chunk := Array new: size.
	filled := 0.
	[ filled < size ] whileTrue: [
		(each := source basicNext) == end ifTrue: [
			done := true.
			source close.
			filled = 0 ifTrue: [ ^ end ].
			^ chunk copyFrom: 1 to: filled ].
		chunk at: (filled := filled + 1) put: each ].
	^ chunk
]

{ #category : 'initialization' }
LazyChunkedCursor >> setSource: aCursor size: anInteger [

	self setSource: aCursor.
	size := anInteger.
	done := false
]
