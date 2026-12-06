"
I am the batch source of `aWebFetchBodyStream lazyLines` and `lazyLinesMaxBytes:`: I read the chunks of the body as `LazyWebFetchChunks` does (waiting inside the read on the call's semaphore, refused in an FFI callback) and split them into lines; `nextBatch` answers an Array of the next lines (Strings), the complete lines of one or more chunks, or nil at the end of the body.

- A line ends at an LF (byte 10); a CR (13) right before the LF is dropped with it, so LF and CR LF end lines, also when a chunk ends between the CR and the LF. A CR without LF is part of its line.
- The bytes after the last LF of a chunk wait for the next chunks; the last line of the body, without LF, comes at the end. An empty body, or one that ends with an LF, has no empty last line.
- Each line is decoded when it is complete, so a character cut between two chunks comes whole. The decoding is WHATWG's UTF-8 decode, as the browsers' `TextDecoder` and WebFetch's event sources do it (`WebFetchEventParser class>>decodeUtf8:from:to:`): it never fails, a byte that is not UTF-8 becomes one U+FFFD, and a byte order mark (EF BB BF) before the first line that I read is dropped, every other U+FEFF kept: at the start of the body, as WHATWG does, when nothing of the body was read before me; I read from where the stream is and cannot know what was read before. (Pharo's `utf8Decoded` drops every U+FEFF and fails on one at the end of its input.) Read `lazyChunks` and decode them yourself for another encoding or a strict decoding.
- A line has at most `maxLineBytes` bytes before its LF (its CR and a byte order mark count; 1 MiB for `lazyLines`, `defaultMaxLineBytes`). A longer one signals `LazyWebFetchLineTooLong` after the complete lines before it, as soon as its bytes pass the limit, without reading on: a body without LF (binary data, a stream that never ends) fails after `maxLineBytes` bytes instead of filling memory, and the waiting bytes of a line never take more than that.
- One `nextBatch` reads chunks until a line is complete (it cannot answer an empty batch nor a part of a line): as many reads as the next line spans, at most `maxLineBytes` bytes. This is the one exception to the rule of one primitive call per `nextBatch`; `lazyChunks` keeps to it.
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
		'chunk',
		'maxLineBytes',
		'tooLong'
	],
	#classVars : [
		'HighBytes'
	],
	#category : 'Lazy-WebFetch',
	#package : 'Lazy-WebFetch'
}

{ #category : 'constants' }
LazyWebFetchLines class >> defaultMaxLineBytes [
	"The longest line of lazyLines, in bytes before its LF: 1 MiB"

	^ 1048576
]

{ #category : 'constants' }
LazyWebFetchLines class >> highBytes [
	"The map of ByteString class>>findFirstInString:inSet:startingAt: that finds a byte of 128 or more"

	^ HighBytes ifNil: [
		| map |
		map := ByteArray new: 256.
		129 to: 256 do: [ :i | map at: i put: 1 ].
		HighBytes := map ]
]

{ #category : 'instance creation' }
LazyWebFetchLines class >> on: aWebFetchBodyStream [

	^ self on: aWebFetchBodyStream maxLineBytes: self defaultMaxLineBytes
]

{ #category : 'instance creation' }
LazyWebFetchLines class >> on: aWebFetchBodyStream maxLineBytes: anInteger [
	"Lines of at most anInteger bytes before their LF (an Integer, at least 1)"

	(anInteger isInteger and: [ anInteger >= 1 ]) ifFalse: [
		^ LazyError signal: 'the longest line must be an Integer of at least 1 byte, not ' , anInteger printString ].
	^ self new setStream: aWebFetchBodyStream maxLineBytes: anInteger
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
	"No more lines: nextBatch answers nil, also after a line that was too long, and the buffer of a long line is dropped"

	ended := true.
	tooLong := false.
	partial := WriteStream on: (ByteArray new: 256).
	lines removeAll.
	super close
]

{ #category : 'private' }
LazyWebFetchLines >> fits: anInteger [
	"Whether the waiting bytes and anInteger more bytes of the same line fit in maxLineBytes; when they do not, the line is too long: drop its bytes and remember it, for the next readLines to signal"

	partial position + anInteger <= maxLineBytes ifTrue: [ ^ true ].
	tooLong := true.
	self takePartial.
	^ false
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
	"Queue the line that ends in the chunk at stop (before its LF): the waiting bytes of the chunks before, then those of the chunk from start to stop, without a CR at the end; answer false, queueing nothing, when the line is longer than maxLineBytes"

	| bytes last |
	partial position + (stop - start + 1) > maxLineBytes ifTrue: [ ^ self fits: stop - start + 1 ].
	partial position = 0 ifTrue: [
		last := stop.
		(last >= start and: [ (chunk at: last) = 13 ]) ifTrue: [ last := last - 1 ].
		self addLine: chunk from: start to: last.
		^ true ].
	partial next: stop - start + 1 putAll: chunk startingAt: start.
	bytes := self takePartial.
	last := bytes size.
	(last > 0 and: [ (bytes at: last) = 13 ]) ifTrue: [ last := last - 1 ].
	self addLine: bytes from: 1 to: last.
	^ true
]

{ #category : 'accessing' }
LazyWebFetchLines >> maxLineBytes [

	^ maxLineBytes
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
	tooLong ifTrue: [ ^ self signalLineTooLong ].
	(count := self readChunk) = 0 ifTrue: [
		ended := true.
		partial position > 0 ifTrue: [
			bytes := self takePartial.
			self addLine: bytes from: 1 to: bytes size.
			lines last isEmpty ifTrue: [ lines removeLast ] ].
		^ self ].
	chunk := count = buffer size
		ifTrue: [ buffer ]
		ifFalse: [ buffer copyFrom: 1 to: count ].
	start := 1.
	high := ByteString findFirstInString: chunk inSet: self class highBytes startingAt: 1.
	[ (lf := chunk indexOf: 10 startingAt: start) > 0 ] whileTrue: [
		(self lineFrom: start to: lf - 1) ifFalse: [
			chunk := nil.
			^ self ].
		start := lf + 1 ].
	(start <= count and: [ self fits: count - start + 1 ]) ifTrue: [
		partial next: count - start + 1 putAll: chunk startingAt: start ].
	chunk := nil
]

{ #category : 'initialization' }
LazyWebFetchLines >> setStream: aWebFetchBodyStream maxLineBytes: anInteger [

	self setStream: aWebFetchBodyStream.
	maxLineBytes := anInteger.
	partial := WriteStream on: (ByteArray new: 256).
	lines := OrderedCollection new.
	atStart := true.
	ended := false.
	tooLong := false.
	high := 0
]

{ #category : 'private' }
LazyWebFetchLines >> signalLineTooLong [

	^ LazyWebFetchLineTooLong new
		maxBytes: maxLineBytes;
		signal
]

{ #category : 'private' }
LazyWebFetchLines >> takePartial [
	"Answer the waiting bytes of a line and empty partial; after a long line, give its grown buffer back"

	| bytes |
	bytes := partial contents.
	partial originalContents size > 65536
		ifTrue: [ partial := WriteStream on: (ByteArray new: 256) ]
		ifFalse: [ partial resetContents ].
	^ bytes
]
