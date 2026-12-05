Extension { #name : 'WebFetchBodyStream' }

{ #category : '*Lazy-WebFetch' }
WebFetchBodyStream >> lazyChunks [
	"A once-only lazy sequence of my bytes from where I am, as ByteArrays of at most 16 KiB, as readInto:startingAt:count: delivers them (see LazyWebFetchChunks). The first terminal reads them, waiting on my call's semaphore when no byte is there, and closes me: at the end of the body the call finishes, an early stop or an error aborts it. A second terminal of this sequence signals LazyAlreadyConsumed; the request is never made again"

	^ LazyWebFetchBody new setSource: (LazyWebFetchChunks on: self) selector: #lazyChunks
]

{ #category : '*Lazy-WebFetch' }
WebFetchBodyStream >> lazyLines [
	"A once-only lazy sequence of the lines of my bytes from where I am, as Strings: split on LF and CR LF, also across the chunks that the host delivers, and decoded as WHATWG's UTF-8 decode does (U+FFFD for a byte that is not UTF-8, a byte order mark at the start of what the sequence reads dropped); the last line without LF comes too; a line of more than 1 MiB before its LF signals LazyWebFetchLineTooLong (see LazyWebFetchLines, and lazyLinesMaxBytes:). The first terminal reads them, waiting on my call's semaphore when no byte is there, and closes me: at the end of the body the call finishes, an early stop or an error aborts it. A second terminal of this sequence signals LazyAlreadyConsumed; the request is never made again"

	^ LazyWebFetchBody new setSource: (LazyWebFetchLines on: self) selector: #lazyLines
]

{ #category : '*Lazy-WebFetch' }
WebFetchBodyStream >> lazyLinesMaxBytes: anInteger [
	"As lazyLines, with lines of at most anInteger bytes before their LF (at least 1) instead of 1 MiB: a longer line signals LazyWebFetchLineTooLong after the lines before it"

	^ LazyWebFetchBody new
		setSource: (LazyWebFetchLines on: self maxLineBytes: anInteger)
		selector: 'lazyLinesMaxBytes: ' , anInteger printString
]
