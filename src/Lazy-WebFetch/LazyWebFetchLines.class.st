"
I am the batch source of `aWebFetchBodyStream lazyLines`: I read the chunks of the body as `LazyWebFetchChunks` does (waiting inside the read on the call's semaphore, refused in an FFI callback) and split them into lines; `nextBatch` answers an Array of the next lines (Strings), the complete lines of one or more chunks, or nil at the end of the body.

- A line ends at an LF (byte 10); a CR (13) right before the LF is dropped with it, so LF and CR LF end lines, also when a chunk ends between the CR and the LF. A CR without LF is part of its line.
- The bytes after the last LF of a chunk wait for the next chunks; the last line of the body, without LF, comes at the end. An empty body, or one that ends with an LF, has no empty last line.
- Each line is decoded when it is complete, so a character cut between two chunks comes whole. The decoding is WHATWG's UTF-8 decode, as the browsers' `TextDecoder` and WebFetch's event sources do it (`WebFetchEventParser class>>decodeUtf8:from:to:`): it never fails, a byte that is not UTF-8 becomes one U+FFFD, and a byte order mark (EF BB BF) before the first line is dropped, every other U+FEFF kept. (Pharo's `utf8Decoded` drops every U+FEFF and fails on one at the end of its input.) Read `lazyChunks` and decode them yourself for another encoding or a strict decoding.
- An error of the body (`WebFetchNetworkError`...) is signalled after the complete lines before it; the bytes of a line that it cut are dropped. `canSkipFailed` is false.
"
Class {
	#name : 'LazyWebFetchLines',
	#superclass : 'LazyWebFetchChunks',
	#instVars : [
		'partial',
		'lines',
		'atStart',
		'ended',
		'high',
		'chunk'
	],
	#classVars : [
		'HighBytes'
	],
	#category : 'Lazy-WebFetch',
	#package : 'Lazy-WebFetch'
}

{ #category : 'constants' }
LazyWebFetchLines class >> highBytes [
	"The map of ByteString class>>findFirstInString:inSet:startingAt: that finds a byte of 128 or more"

	^ HighBytes ifNil: [
		| map |
		map := ByteArray new: 256.
		129 to: 256 do: [ :i | map at: i put: 1 ].
		HighBytes := map ]
]

{ #category : 'private' }
LazyWebFetchLines >> addLine: aByteArray from: start to: stop [
	"Queue the line of the bytes start to stop of aByteArray (the chunk being split, or the bytes of a line that spans chunks), without its LF and the CR before it, decoded; for the first line, without the byte order mark before it. A line of the chunk that is ASCII is copied as it is; the decoder reads the others, from their first byte of 128 or more (which is in the line: its search never runs past the line)"

	| from size |
	from := start.
	(atStart and: [ stop - start >= 2 and: [ (aByteArray at: start) = 16rEF and: [ (aByteArray at: start + 1) = 16rBB and: [ (aByteArray at: start + 2) = 16rBF ] ] ] ])
		ifTrue: [ from := start + 3 ].
	atStart := false.
	(aByteArray == chunk and: [ self isAsciiFrom: from to: stop ]) ifFalse: [
		^ lines addLast: (WebFetchEventParser decodeUtf8: aByteArray from: from to: stop) ].
	size := stop - from + 1.
	lines addLast: ((ByteString new: size)
		replaceFrom: 1 to: size with: chunk startingAt: from;
		yourself)
]

{ #category : 'lifecycle' }
LazyWebFetchLines >> close [

	partial resetContents.
	lines removeAll.
	super close
]

{ #category : 'private' }
LazyWebFetchLines >> isAsciiFrom: start to: stop [
	"Whether the chunk being split has no byte of 128 or more from start to stop. high is the first such byte at or after the lines before (0: none up to the end of the chunk); the lines of a chunk come in order, so each search starts after the one before and a chunk is searched once"

	high = 0 ifTrue: [ ^ true ].
	high < start ifTrue: [ high := ByteString findFirstInString: chunk inSet: self class highBytes startingAt: start ].
	^ high = 0 or: [ high > stop ]
]

{ #category : 'private' }
LazyWebFetchLines >> lineFrom: start to: stop [
	"Queue the line that ends in the chunk at stop (before its LF): the waiting bytes of the chunks before, then those of the chunk from start to stop, without a CR at the end"

	| bytes last |
	partial position = 0 ifTrue: [
		last := stop.
		(last >= start and: [ (chunk at: last) = 13 ]) ifTrue: [ last := last - 1 ].
		^ self addLine: chunk from: start to: last ].
	partial next: stop - start + 1 putAll: chunk startingAt: start.
	bytes := partial contents.
	partial resetContents.
	last := bytes size.
	(last > 0 and: [ (bytes at: last) = 13 ]) ifTrue: [ last := last - 1 ].
	self addLine: bytes from: 1 to: last
]

{ #category : 'reading' }
LazyWebFetchLines >> nextBatch [
	"An Array of the next lines (Strings), or nil at the end of the body"

	| answer |
	[ lines isEmpty ] whileTrue: [
		ended ifTrue: [ ^ nil ].
		self readLines ].
	answer := lines asArray.
	lines removeAll.
	^ answer
]

{ #category : 'private' }
LazyWebFetchLines >> readLines [
	"Read one chunk (waiting for it) and queue its complete lines; the bytes after its last LF wait in partial. At the end of the body, queue the last line when it has bytes. A read of fewer bytes than my buffer holds is split in a copy of its size: the searches of the primitives run to the end of their argument, and the end of my buffer holds the stale bytes of earlier reads, so each chunk costs its size, not 16 KiB"

	| count start lf bytes |
	(count := self readChunk) = 0 ifTrue: [
		ended := true.
		partial position > 0 ifTrue: [
			bytes := partial contents.
			partial resetContents.
			self addLine: bytes from: 1 to: bytes size.
			lines last isEmpty ifTrue: [ lines removeLast ] ].
		^ self ].
	chunk := count = buffer size
		ifTrue: [ buffer ]
		ifFalse: [ buffer copyFrom: 1 to: count ].
	start := 1.
	high := ByteString findFirstInString: chunk inSet: self class highBytes startingAt: 1.
	[ (lf := chunk indexOf: 10 startingAt: start) > 0 ] whileTrue: [
		self lineFrom: start to: lf - 1.
		start := lf + 1 ].
	start <= count ifTrue: [ partial next: count - start + 1 putAll: chunk startingAt: start ].
	chunk := nil
]

{ #category : 'initialization' }
LazyWebFetchLines >> setStream: aWebFetchBodyStream [

	super setStream: aWebFetchBodyStream.
	partial := WriteStream on: (ByteArray new: 256).
	lines := OrderedCollection new.
	atStart := true.
	ended := false.
	high := 0
]
