"
I am the batch source of `aWebFetchBodyStream lazyChunks` (the protocol of `LazySequence opening:`): `nextBatch` answers a one-element Array with the next chunk of the body, the bytes that one `readInto:startingAt:count:` of the body stream delivers (at most `chunkBytes`, 16 KiB), or nil at the end of the body; `close` closes the body stream (idempotent).

Waiting. When no byte is there, `nextBatch` waits inside the read of the body stream (`WebFetchBodyStream>>waitAndReadInto:startingAt:count:`), on the semaphore of its `WebFetchCall`, which the host signals: the process sleeps, the other processes run and, on WebAssembly, the VM returns to the JavaScript event loop. I never poll and have no waiting state of my own. Inside an FFI callback, where no event of the host can come, a read that would wait signals `WebFetchInCallback` and leaves the call open (as the body stream does): a `LazyCursor` can read on after the callback, while a terminal unwinds and closes me, which aborts the call. Bytes that are there already are read in a callback too.

Errors of the body (`WebFetchNetworkError`, `WebFetchTimeout`, `WebFetchAborted`...) are signalled by the `nextBatch` after the chunks before them, and cannot be skipped (`canSkipFailed` is false).

`close` closes the body stream: after the end of the body the call is finished; before it, the call is aborted (the host stops reading). A session that ended signals `WebFetchSessionEnded` at the next read.
"
Class {
	#name : 'LazyWebFetchChunks',
	#superclass : 'Object',
	#instVars : [
		'stream',
		'buffer',
		'closed'
	],
	#category : 'Lazy-WebFetch',
	#package : 'Lazy-WebFetch'
}

{ #category : 'constants' }
LazyWebFetchChunks class >> chunkBytes [
	"The most bytes that one read asks for: the size of the buffer of a WebFetchBodyStream"

	^ 16384
]

{ #category : 'instance creation' }
LazyWebFetchChunks class >> on: aWebFetchBodyStream [

	^ self new setStream: aWebFetchBodyStream
]

{ #category : 'testing' }
LazyWebFetchChunks >> canSkipFailed [

	^ false
]

{ #category : 'lifecycle' }
LazyWebFetchChunks >> close [
	"Close the body stream once: the call finishes after the end of the body and is aborted before it"

	closed ifTrue: [ ^ self ].
	closed := true.
	buffer := nil.
	stream close
]

{ #category : 'testing' }
LazyWebFetchChunks >> isClosed [

	^ closed
]

{ #category : 'reading' }
LazyWebFetchChunks >> nextBatch [
	"A one-element Array with the next chunk, or nil at the end of the body"

	| count chunk |
	(count := self readChunk) = 0 ifTrue: [ ^ nil ].
	count = buffer size
		ifTrue: [
			chunk := buffer.
			buffer := nil ]
		ifFalse: [ chunk := buffer copyFrom: 1 to: count ].
	^ Array with: chunk
]

{ #category : 'private' }
LazyWebFetchChunks >> readChunk [
	"Read the next bytes of the body into my buffer, as many as are there (at most chunkBytes), waiting for one when none is; answer their count, 0 at the end of the body (and after close)"

	closed ifTrue: [ ^ 0 ].
	buffer ifNil: [ buffer := ByteArray new: self class chunkBytes ].
	^ stream readInto: buffer startingAt: 1 count: buffer size
]

{ #category : 'initialization' }
LazyWebFetchChunks >> setStream: aWebFetchBodyStream [

	stream := aWebFetchBodyStream.
	closed := false
]

{ #category : 'accessing' }
LazyWebFetchChunks >> stream [

	^ stream
]
