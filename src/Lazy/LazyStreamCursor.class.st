"
I am the cursor of a stream source: next until the stream is atEnd.
"
Class {
	#name : 'LazyStreamCursor',
	#superclass : 'LazyStageCursor',
	#instVars : [
		'stream'
	],
	#category : 'Lazy-Cursors',
	#package : 'Lazy',
	#tag : 'Cursors'
}

{ #category : 'reading' }
LazyStreamCursor >> basicNext [

	stream atEnd ifTrue: [ ^ end ].
	^ stream next
]

{ #category : 'initialization' }
LazyStreamCursor >> setStream: aStream end: anObject [

	stream := aStream.
	end := anObject
]
