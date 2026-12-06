"
I am a fake body stream for the split tests: each `readInto:startingAt:count:` copies at most one of my pieces (ByteArrays), the rest of it at the next read, and answers 0 after the last (or, after `failAtEnd`, signals an Error there, as a body cut by a network error); `close` counts. With me, a test cuts a body exactly where it wants.
"
Class {
	#name : 'LazyWebFetchPieces',
	#superclass : 'Object',
	#instVars : [
		'pieces',
		'index',
		'offset',
		'closeCount',
		'readCount',
		'failAtEnd'
	],
	#category : 'Lazy-WebFetch-Tests',
	#package : 'Lazy-WebFetch-Tests'
}

{ #category : 'instance creation' }
LazyWebFetchPieces class >> on: aCollectionOfByteArrays [

	^ self new setPieces: aCollectionOfByteArrays
]

{ #category : 'lifecycle' }
LazyWebFetchPieces >> close [

	closeCount := closeCount + 1
]

{ #category : 'accessing' }
LazyWebFetchPieces >> closeCount [

	^ closeCount
]

{ #category : 'initialization' }
LazyWebFetchPieces >> failAtEnd [
	"After the last piece, a read signals an Error instead of answering 0"

	failAtEnd := true
]

{ #category : 'reading' }
LazyWebFetchPieces >> readCount [

	^ readCount
]

{ #category : 'reading' }
LazyWebFetchPieces >> readInto: aByteArray startingAt: startIndex count: count [

	| piece n |
	readCount := readCount + 1.
	[ index <= pieces size and: [ offset >= (pieces at: index) size ] ] whileTrue: [
		index := index + 1.
		offset := 0 ].
	index > pieces size ifTrue: [
		failAtEnd == true ifTrue: [ ^ Error signal: 'the body failed' ].
		^ 0 ].
	piece := pieces at: index.
	n := count min: piece size - offset.
	aByteArray replaceFrom: startIndex to: startIndex + n - 1 with: piece startingAt: offset + 1.
	offset := offset + n.
	^ n
]

{ #category : 'initialization' }
LazyWebFetchPieces >> setPieces: aCollectionOfByteArrays [

	pieces := aCollectionOfByteArrays asArray.
	index := 1.
	offset := 0.
	closeCount := 0.
	readCount := 0
]
