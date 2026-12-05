Extension { #name : 'WebFetchBodyStream' }

{ #category : '*Lazy-WebFetch' }
WebFetchBodyStream >> lazyChunks [
	"A once-only lazy sequence of my bytes from where I am, as ByteArrays of at most 16 KiB, as readInto:startingAt:count: delivers them (see LazyWebFetchChunks). The first terminal reads them, waiting on my call's semaphore when no byte is there, and closes me: at the end of the body the call finishes, an early stop or an error aborts it. A second terminal signals LazyAlreadyConsumed; the request is never made again"

	^ LazyWebFetchBody new setSource: (LazyWebFetchChunks on: self) selector: #lazyChunks
]

{ #category : '*Lazy-WebFetch' }
WebFetchBodyStream >> lazyLines [
	"A once-only lazy sequence of the lines of my bytes from where I am, as Strings: split on LF and CR LF, also across the chunks that the host delivers, and decoded as WHATWG's UTF-8 decode does (U+FFFD for a byte that is not UTF-8, a byte order mark before the first line dropped); the last line without LF comes too (see LazyWebFetchLines). The first terminal reads them, waiting on my call's semaphore when no byte is there, and closes me: at the end of the body the call finishes, an early stop or an error aborts it. A second terminal signals LazyAlreadyConsumed; the request is never made again"

	^ LazyWebFetchBody new setSource: (LazyWebFetchLines on: self) selector: #lazyLines
]
