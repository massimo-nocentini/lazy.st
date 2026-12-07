"
I am the source of `SimdCSV lazyRecordsFrom: aSource configure: aBlock`: the records of a new `SimdCSVReader` on aSource, which aBlock configures (`aBlock value: reader`: fields, converters, header, dialect, `batchBytes:`...), read through its batch source protocol (`nextBatch`, `close`, `canSkipFailed`, `skipFailed`).

- Over a String, a ByteArray or a FileReference I am re-iterable: each terminal makes and configures a new reader, and closes it when it ends or stops early.
- Over a stream I am once-only: the stream is consumed by reading, and the reader closes it, so a second terminal signals `LazyAlreadyConsumed`.

The records come a batch at a time (the reader's `firstBatchBytes`, 64 KiB, growing to its `batchBytes`, 1 MiB: I send the reader `startSmall` before aBlock, so that a header read by aBlock does not start it in full batches, as it does for an eager read), so its converters run up to a batch ahead of the consumer. A record that cannot be read is signalled after the records before it, at the pull that reaches it, and `skipFailed: SimdCSVError` (or any of its subclasses) passes it, as the reader's `skipFailedRecord` does.

A handler that changes the reader's configuration (a separator, a dialect, a converter) and lets the pipeline go on loses no record: the record that an escaping error abandoned is read again, from its start, with the new configuration, and each record comes at most once (simdcsv.st e95d735). A reader belongs to one process at a time: so does a once-only sequence over a stream, and each terminal of a re-iterable one reads its own reader.
"
Class {
	#name : 'LazySimdCSVRecords',
	#superclass : 'LazyOpeningSource',
	#instVars : [
		'source',
		'configure',
		'opened',
		'consumer'
	],
	#category : 'Lazy-SimdCSV',
	#package : 'Lazy-SimdCSV'
}

{ #category : 'instance creation' }
LazySimdCSVRecords class >> on: aSource configure: aBlock [

	^ self new setSource: aSource configure: aBlock
]

{ #category : 'testing' }
LazySimdCSVRecords >> isReiterable [
	"Whether each terminal can read my source again: a String, a ByteArray or a file, not a stream"

	^ source isString or: [ (source isMemberOf: ByteArray) or: [ source isKindOf: AbstractFileReference ] ]
]

{ #category : 'private' }
LazySimdCSVRecords >> openReader [
	"A new SimdCSVReader on my source, configured; for a stream, once"

	| reader |
	self isReiterable ifFalse: [
		opened ifTrue: [ ^ LazyAlreadyConsumed new sequence: self consumer: consumer; signal ].
		opened := true.
		consumer := LazyAlreadyConsumed terminalIn: thisContext ].
	reader := SimdCSVReader on: source.
	"I read by nextBatch: the reader starts with a small batch, also when aBlock reads a header first (a simdcsv.st with startSmall; an older one starts small at a first nextBatch, or always)"
	(reader respondsTo: #startSmall) ifTrue: [ reader startSmall ].
	[ configure value: reader ] ifCurtailed: [ reader close ].
	^ reader
]

{ #category : 'printing' }
LazySimdCSVRecords >> printRecipeOn: aStream [

	aStream
		nextPutAll: 'SimdCSV lazyRecordsFrom: ';
		nextPutAll: (source printStringLimitedTo: 40);
		nextPutAll: ' configure: [...]'
]

{ #category : 'initialization' }
LazySimdCSVRecords >> setSource: aSource configure: aBlock [

	source := aSource.
	configure := aBlock.
	opened := false.
	self setBlock: [ self openReader ] kind: #batch
]
