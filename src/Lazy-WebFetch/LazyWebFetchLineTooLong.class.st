"
I am signalled by `aWebFetchBodyStream lazyLines` (and `lazyLinesMaxBytes:`) when a line of the body has more than `maxBytes` bytes before its LF: after the complete lines before it, as soon as the bytes of the line pass the limit, without reading on. A body that is not text, or a stream that never ends without LF, fails so instead of filling memory. Read longer lines with `lazyLinesMaxBytes:`, or the bytes with `lazyChunks`.
"
Class {
	#name : 'LazyWebFetchLineTooLong',
	#superclass : 'Error',
	#instVars : [
		'maxBytes'
	],
	#category : 'Lazy-WebFetch',
	#package : 'Lazy-WebFetch'
}

{ #category : 'accessing' }
LazyWebFetchLineTooLong >> maxBytes [
	"The longest line allowed, in bytes before its LF"

	^ maxBytes
]

{ #category : 'accessing' }
LazyWebFetchLineTooLong >> maxBytes: anInteger [

	maxBytes := anInteger
]

{ #category : 'accessing' }
LazyWebFetchLineTooLong >> messageText [

	^ messageText ifNil: [ 'a line of the body is longer than ' , maxBytes printString , ' bytes; read longer ones with lazyLinesMaxBytes:, or the bytes with lazyChunks' ]
]
