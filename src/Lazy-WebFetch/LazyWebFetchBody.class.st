"
I am the source of `aWebFetchBodyStream lazyChunks` and `aWebFetchBodyStream lazyLines`: a once-only source (as `LazySequence fromBatchSource:`) over a `LazyWebFetchChunks` or a `LazyWebFetchLines`, which reads the body stream from where it is. I only print myself as the message that made me; printing never reads the body.

A web request is never made again by a second terminal: it signals `LazyAlreadyConsumed`. A pipeline over a body is one terminal, or one `cursor`.
"
Class {
	#name : 'LazyWebFetchBody',
	#superclass : 'LazyOnceOnlySource',
	#instVars : [
		'selector'
	],
	#category : 'Lazy-WebFetch',
	#package : 'Lazy-WebFetch'
}

{ #category : 'printing' }
LazyWebFetchBody >> printRecipeOn: aStream [

	aStream
		nextPutAll: 'aWebFetchBodyStream ';
		nextPutAll: selector
]

{ #category : 'initialization' }
LazyWebFetchBody >> setSource: aBatchSource selector: aSymbol [

	selector := aSymbol.
	self setSource: aBatchSource kind: #batch
]
