"
I check Lazy-SimdCSV, on the backend that the VM gives (the plugin, or SimdCSV's Smalltalk backend without it): `lazyRecordsFrom:configure:` is re-iterable over a String, a ByteArray and a file (a new reader, configured again, for each terminal), once-only over a stream; `aSimdCSVReader lazy` reads from where the reader is and closes it; an early stop closes the reader; a record that cannot be read comes after every record before it, at several batch sizes, by push and by pull, and `skipFailed:` passes it; printing runs nothing.
"
Class {
	#name : 'LazySimdCSVTest',
	#superclass : 'TestCase',
	#instVars : [
		'directory'
	],
	#category : 'Lazy-SimdCSV-Tests',
	#package : 'Lazy-SimdCSV-Tests'
}

{ #category : 'helpers' }
LazySimdCSVTest >> badAt: anInteger of: aCount [
	"aCount lines n,3n,namen whose line anInteger has x instead of n"

	^ String streamContents: [ :out |
		  1 to: aCount do: [ :i |
			  i = anInteger
				  ifTrue: [ out nextPut: $x ]
				  ifFalse: [ out print: i ].
			  out nextPut: $,; print: i * 3; nextPutAll: ',name'; print: i; lf ] ]
]

{ #category : 'helpers' }
LazySimdCSVTest >> lines: anInteger [

	^ self badAt: 0 of: anInteger
]

{ #category : 'helpers' }
LazySimdCSVTest >> recordsBeforeFailureOf: aBlock [
	"{ the records that aBlock pushed into the block it is given before a SimdCSVConversionError. that error, or nil }"

	| count error |
	count := 0.
	error := [
	         aBlock value: [ :record | count := count + 1 ].
	         nil ]
		         on: SimdCSVConversionError
		         do: [ :e | e return: e ].
	^ {
		  count.
		  error }
]

{ #category : 'running' }
LazySimdCSVTest >> tearDown [

	directory ifNotNil: [
		[ directory deleteAll ]
			on: Error
			do: [ :error | error return: nil ].
		directory := nil ].
	super tearDown
]

{ #category : 'helpers' }
LazySimdCSVTest >> typed [

	^ [ :reader |
	  reader
		  addIntegerField;
		  addIntegerField;
		  addField ]
]

{ #category : 'tests' }
LazySimdCSVTest >> testEarlyStopClosesTheReader [

	| reader seq |
	reader := SimdCSVReader on: (self lines: 5000) asByteArray.
	self typed value: reader.
	seq := reader lazy select: [ :record | (record at: 1) odd ].
	self assert: ((seq take: 3) collect: [ :record | record at: 2 ]) asArray equals: #( 3 9 15 ).
	self assert: reader isClosed.
	reader := SimdCSVReader on: (self lines: 5000).
	self typed value: reader.
	self assert: (reader lazy detect: [ :record | (record at: 1) = 7 ]) equals: #( 7 21 'name7' ).
	self assert: reader isClosed
]

{ #category : 'tests' }
LazySimdCSVTest >> testHeaderInTheConfigurationStartsSmall [
	"A configuration block that reads a header (skipHeader) reads before the first nextBatch, which would start the reader in full batches (1 MiB): lazyRecordsFrom:configure: sends it startSmall first, so that the first record of 20,000 (about 400 KB) indexes a first small batch (64 KiB), not the whole input (simdcsv.st's SimdCSVTestCountingBackend counts the units indexed)"

	| counting text first |
	(SimdCSVReader canUnderstand: #startSmall) ifFalse: [ ^ self skip: 'a simdcsv.st without startSmall starts small at a first nextBatch, or always' ].
	counting := Smalltalk globals at: #SimdCSVTestCountingBackend ifAbsent: [ ^ self skip: 'SimdCSV-Tests (SimdCSVTestCountingBackend) is not loaded' ].
	text := (String streamContents: [ :out |
		         out nextPutAll: 'n,m,name'; lf.
		         out nextPutAll: (self lines: 20000) ]) asByteArray.
	counting := counting on: SimdCSVBackend current.
	[
	SimdCSVBackend testHook: #backend value: counting.
	first := (SimdCSV lazyRecordsFrom: text configure: [ :reader |
		          reader skipHeader.
		          reader
			          addIntegerField;
			          addIntegerField;
			          addField ]) first ] ensure: [ SimdCSVBackend testHook: #backend value: nil ].
	self assert: first equals: #( 1 3 'name1' ).
	self assert: counting units <= 65536 description: [ counting units printString , ' units indexed for the first record' ]
]

{ #category : 'tests' }
LazySimdCSVTest >> testFailureAfterRecords [
	"The record that cannot be read (record 1000) comes after the 999 before it, at every batch size, by push and by pull; skipFailed: passes it"

	| text expected |
	text := (self badAt: 1000 of: 3000) asByteArray.
	expected := (1 to: 3000) asArray copyWithout: 1000.
	#( 16 4096 1048576 ) do: [ :bytes |
		| seq |
		seq := SimdCSV lazyRecordsFrom: text configure: [ :reader |
			       self typed value: reader.
			       reader
				       firstBatchBytes: (bytes min: 65536);
				       batchBytes: bytes ].
		{
			[ :each | seq do: each ].
			[ :each | (seq collect: [ :record | record ]) inject: 0 into: [ :sum :record | each value: record. sum + 1 ] ].
			[ :each | seq cursor do: each ].
			[ :each |
			| cursor record |
			cursor := seq cursor.
			[ (record := cursor next) notNil ] whileTrue: [ each value: record ] ] } do: [ :reading |
			| result |
			result := self recordsBeforeFailureOf: reading.
			self assert: result first equals: 999.
			self assert: result second notNil ].
		self assert: ((seq skipFailed: SimdCSVConversionError) collect: [ :record | record at: 1 ]) asArray equals: expected.
		self assert: ((seq skipFailed: SimdCSVError) collect: [ :record | record at: 1 ]) cursor upToEnd equals: expected ]
]

{ #category : 'tests' }
LazySimdCSVTest >> testPrintingRunsNothing [

	| seq configured |
	configured := 0.
	seq := (SimdCSV lazyRecordsFrom: 'a,b' , String lf configure: [ :reader | configured := configured + 1 ]) take: 1.
	self assert: (seq printString includesSubstring: 'SimdCSV lazyRecordsFrom: ').
	self assert: configured equals: 0.
	self assert: seq asArray equals: #( #( 'a' 'b' ) ).
	self assert: configured equals: 1
]

{ #category : 'tests' }
LazySimdCSVTest >> testReaderLazyIsOnceOnly [

	| reader seq |
	reader := SimdCSVReader on: (self lines: 10).
	self typed value: reader.
	self assert: reader next equals: #( 1 3 'name1' ).
	seq := reader lazy collect: [ :record | record at: 1 ].
	self assert: seq asArray equals: (2 to: 10) asArray.
	self assert: reader isClosed.
	self should: [ seq asArray ] raise: LazyAlreadyConsumed
]

{ #category : 'tests' }
LazySimdCSVTest >> testReiterableSources [
	"Over a String, a ByteArray and a file each terminal reads with a new reader, configured again; over a stream the sequence is once-only"

	| text expected file configured |
	text := self lines: 2000.
	expected := (1 to: 2000) asArray collect: [ :i | { i. i * 3. 'name' , i printString } ].
	directory := (FileReference newTempFilePrefix: 'lazy-simdcsv-' suffix: '') ensureCreateDirectory.
	file := directory / 'lines.csv'.
	file binaryWriteStreamDo: [ :out | out nextPutAll: text asByteArray ].
	{
		text.
		text asByteArray.
		file } do: [ :source |
		| seq |
		configured := 0.
		seq := SimdCSV lazyRecordsFrom: source configure: [ :reader |
			       configured := configured + 1.
			       self typed value: reader ].
		self assert: seq asArray equals: expected.
		self assert: seq cursor upToEnd equals: expected.
		self assert: (seq inject: 0 into: [ :sum :record | sum + (record at: 2) ]) equals: 3 * 2000 * 2001 / 2.
		self assert: (seq first: 2) equals: (expected first: 2).
		self assert: configured equals: 4 ].
	self assert: (SimdCSV lazyRecordsFrom: text) asArray first equals: #( '1' '3' 'name1' ).
	{
		(ReadStream on: text).
		(ReadStream on: text asByteArray).
		file binaryReadStream } do: [ :stream |
		| seq |
		seq := SimdCSV lazyRecordsFrom: stream configure: self typed.
		self assert: seq asArray equals: expected.
		self should: [ seq asArray ] raise: LazyAlreadyConsumed.
		stream close ]
]
