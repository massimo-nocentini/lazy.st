Extension { #name : 'SimdCSV' }

{ #category : '*Lazy-SimdCSV' }
SimdCSV class >> lazyRecordsFrom: aSource [
	"A lazy sequence of the records of aSource (Arrays of Strings): re-iterable over a String, a ByteArray or a FileReference, once-only over a stream (see LazySimdCSVRecords)"

	^ self lazyRecordsFrom: aSource configure: [ :reader | ]
]

{ #category : '*Lazy-SimdCSV' }
SimdCSV class >> lazyRecordsFrom: aSource configure: aBlock [
	"A lazy sequence of the records of a SimdCSVReader on aSource that aBlock configures (aBlock value: reader): re-iterable over a String, a ByteArray or a FileReference (a new reader for each terminal), once-only over a stream (see LazySimdCSVRecords)"

	^ LazySimdCSVRecords on: aSource configure: aBlock
]
