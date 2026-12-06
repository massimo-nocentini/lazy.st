"
I check the splitting of `LazyWebFetchLines` and the chunks of `LazyWebFetchChunks` over a fake body stream (`LazyWebFetchPieces`) that cuts a body exactly where a test wants: the lines are the same whatever the cuts, at every position and every pair of positions (inside a CR LF, inside the 2, 3 and 4 bytes of a UTF-8 character, inside the byte order mark), by push and by pull; the edge cases of empty lines, a last line without LF, a CR without LF, an empty body; a byte that is not UTF-8 becomes U+FFFD, wherever the cuts are; `take:` reads no chunk more than it needs and closes the body once; printing reads nothing; a body is read once. These tests need neither the WebFetch plugin nor a host.
"
Class {
	#name : 'LazyWebFetchSplitTest',
	#superclass : 'TestCase',
	#category : 'Lazy-WebFetch-Tests',
	#package : 'Lazy-WebFetch-Tests'
}

{ #category : 'helpers' }
LazyWebFetchSplitTest class >> body [
	"A body of six lines: a byte order mark, LF and CR LF line ends, empty lines, characters of 2, 3 and 4 bytes in UTF-8, a CR without LF, and a last line without LF"

	^ ByteArray streamContents: [ :out |
		out
			nextPutAll: #[ 16rEF 16rBB 16rBF ];
			nextPutAll: 'first' asByteArray; nextPut: 10;
			nextPutAll: self unicodeLine utf8Encoded; nextPut: 13; nextPut: 10;
			nextPut: 13; nextPut: 10;
			nextPut: 10;
			nextPutAll: 'a' asByteArray; nextPut: 13; nextPutAll: 'b' asByteArray; nextPut: 10;
			nextPutAll: self lastLine utf8Encoded ]
]

{ #category : 'helpers' }
LazyWebFetchSplitTest class >> bodyLines [

	^ { 'first'. self unicodeLine. ''. ''. 'a' , (String with: Character cr) , 'b'. self lastLine }
]

{ #category : 'helpers' }
LazyWebFetchSplitTest class >> lastLine [

	^ 'last ' , (String with: (Character value: 16r2713))
]

{ #category : 'helpers' }
LazyWebFetchSplitTest class >> unicodeLine [
	"café, a check mark and a smiling face: 2, 3 and 4 bytes in UTF-8"

	^ 'caf' , (String with: (Character value: 16rE9)) , ' ' , (String with: (Character value: 16r2713)) , ' ' , (String with: (Character value: 16r1F642))
]

{ #category : 'helpers' }
LazyWebFetchSplitTest >> bytes: aString [
	"aString as bytes, with \n for an LF, \r for a CR and \b for the byte order mark"

	^ ByteArray streamContents: [ :out |
		| in |
		in := aString readStream.
		[ in atEnd ] whileFalse: [
			| each |
			each := in next.
			each = $\
				ifTrue: [
					each := in next.
					each = $n ifTrue: [ out nextPut: 10 ].
					each = $r ifTrue: [ out nextPut: 13 ].
					each = $b ifTrue: [ out nextPutAll: #[ 16rEF 16rBB 16rBF ] ] ]
				ifFalse: [ out nextPut: each asInteger ] ] ]
]

{ #category : 'helpers' }
LazyWebFetchSplitTest >> chunksOf: pieces [

	^ (self sequence: #lazyChunks on: (LazyWebFetchPieces on: pieces)) asArray
]

{ #category : 'helpers' }
LazyWebFetchSplitTest >> cuts: aByteArray at: positions [
	"aByteArray cut before each of positions (ascending, in 1 .. size + 1), without empty pieces"

	| pieces from |
	pieces := OrderedCollection new.
	from := 1.
	(positions copyWith: aByteArray size + 1) do: [ :each |
		each > from ifTrue: [ pieces add: (aByteArray copyFrom: from to: each - 1) ].
		from := from max: each ].
	^ pieces asArray
]

{ #category : 'helpers' }
LazyWebFetchSplitTest >> expectedLinesOf: aByteArray [
	"The lines of a whole body, computed another way: decoded at once, the byte order mark dropped, split on LF, the CR before each LF dropped"

	| string parts |
	string := WebFetchEventParser decodeUtf8: aByteArray from: 1 to: aByteArray size.
	(string notEmpty and: [ string first = (Character value: 16rFEFF) ]) ifTrue: [ string := string allButFirst ].
	string isEmpty ifTrue: [ ^ #(  ) ].
	parts := (string splitOn: Character lf) asArray.
	parts last isEmpty ifTrue: [ parts := parts allButLast ].
	^ parts withIndexCollect: [ :each :i |
		((i < parts size or: [ string last = Character lf ]) and: [ each notEmpty and: [ each last = Character cr ] ])
			ifTrue: [ each allButLast ]
			ifFalse: [ each ] ]
]

{ #category : 'helpers' }
LazyWebFetchSplitTest >> linesOf: pieces [
	"The lines of pieces by push (asArray) and by pull (a cursor), which must agree; the body is closed once by each"

	| push pull stream cursor |
	stream := LazyWebFetchPieces on: pieces.
	push := (self sequence: #lazyLines on: stream) asArray.
	self assert: stream closeCount equals: 1.
	stream := LazyWebFetchPieces on: pieces.
	cursor := (self sequence: #lazyLines on: stream) cursor.
	pull := OrderedCollection new.
	[ cursor atEnd ] whileFalse: [ pull add: cursor next ].
	self assert: stream closeCount equals: 1.
	self assert: pull asArray equals: push.
	^ push
]

{ #category : 'helpers' }
LazyWebFetchSplitTest >> sequence: aSelector on: aBodyStream [
	"What aBodyStream lazyChunks or lazyLines would answer, were it a WebFetchBodyStream"

	^ LazyWebFetchBody new
		setSource: ((aSelector = #lazyLines ifTrue: [ LazyWebFetchLines ] ifFalse: [ LazyWebFetchChunks ]) on: aBodyStream)
		selector: aSelector
]

{ #category : 'tests' }
LazyWebFetchSplitTest >> testAsciiAndOtherLinesInOneChunk [
	"ASCII lines (copied as they are) and lines with other characters (decoded) in turn in one chunk; then a short ASCII chunk read over the bytes of a longer one with high bytes, which stay in the buffer after it"

	| eacute check line lines |
	eacute := String with: (Character value: 16rE9).
	check := String with: (Character value: 16r2713).
	lines := { 'a'. eacute. 'b'. 'c'. check , 'x'. 'x' , check. ''. 'd'. eacute , eacute }.
	self assert: (self linesOf: { ((lines inject: '' into: [ :all :each | all , each , (String with: Character lf) ]) utf8Encoded) }) equals: lines.
	line := (String new: 100 withAll: (Character value: 16rE9)) utf8Encoded.
	self
		assert: (self linesOf: { line , #[ 10 ]. 'abc' asByteArray , #[ 10 ]. 'de' asByteArray. #[ 10 ] , 'f' asByteArray })
		equals: { String new: 100 withAll: (Character value: 16rE9). 'abc'. 'de'. 'f' }
]

{ #category : 'tests' }
LazyWebFetchSplitTest >> testBodyReadOnce [

	| sequence |
	sequence := self sequence: #lazyLines on: (LazyWebFetchPieces on: { self bytes: 'a\nb' }).
	self assert: sequence asArray equals: #( 'a' 'b' ).
	self should: [ sequence asArray ] raise: LazyAlreadyConsumed.
	sequence := self sequence: #lazyChunks on: (LazyWebFetchPieces on: { self bytes: 'a\nb' }).
	self deny: sequence isEmpty.
	self should: [ sequence asArray ] raise: LazyAlreadyConsumed
]

{ #category : 'tests' }
LazyWebFetchSplitTest >> testChunksAsTheyAreRead [
	"A chunk is what one read delivers, at most 16 KiB"

	| pieces chunks |
	pieces := { #[ 1 2 3 ]. #[ 4 ]. ByteArray new: 20000 withAll: 7 }.
	chunks := self chunksOf: pieces.
	self assert: (chunks collect: [ :each | each size ]) equals: #( 3 1 16384 3616 ).
	self assert: (chunks inject: #[  ] into: [ :all :each | all , each ]) equals: (pieces inject: #[  ] into: [ :all :each | all , each ]).
	self assert: (chunks allSatisfy: [ :each | each class == ByteArray ]).
	self assert: (self chunksOf: #(  )) equals: #(  )
]

{ #category : 'tests' }
LazyWebFetchSplitTest >> testFullChunksAreHandedOver [
	"A chunk of a full read (16 KiB) is the buffer it was read into, handed over: the next read goes into a new buffer, so the chunks collected before keep their bytes"

	| pieces chunks |
	pieces := (1 to: 3) collect: [ :i | ((1 to: 16384) collect: [ :k | k + i \\ 256 ]) asByteArray ].
	chunks := self chunksOf: pieces , { #[ 9 9 ] }.
	self assert: chunks size equals: 4.
	self assert: chunks allButLast equals: pieces.
	self assert: chunks last equals: #[ 9 9 ].
	self assert: (chunks asIdentitySet size) equals: 4.
	chunks := (self sequence: #lazyChunks on: (LazyWebFetchPieces on: pieces)) cursor.
	pieces do: [ :each | self assert: chunks next equals: each ].
	self assert: chunks next isNil
]

{ #category : 'tests' }
LazyWebFetchSplitTest >> testEdgeCases [
	"Empty lines, a last line without LF, a CR without LF, the byte order mark, an empty body: at every cut"

	{
		'' -> #(  ).
		'x' -> #( 'x' ).
		'x\n' -> #( 'x' ).
		'\n' -> #( '' ).
		'\n\n' -> #( '' '' ).
		'\r\n' -> #( '' ).
		'x\r\ny' -> #( 'x' 'y' ).
		'x\r' -> { 'x' , (String with: Character cr) }.
		'\r' -> { String with: Character cr }.
		'x\r\r\n' -> { 'x' , (String with: Character cr) }.
		'\b' -> #(  ).
		'\b\n' -> #( '' ).
		'\bx' -> #( 'x' ).
		'x\n\b' -> { 'x'. String with: (Character value: 16rFEFF) } } do: [ :each |
		| bytes |
		bytes := self bytes: each key.
		self assert: (self expectedLinesOf: bytes) equals: each value.
		self assert: (self linesOf: { bytes }) equals: each value.
		0 to: bytes size do: [ :cut |
			self assert: (self linesOf: (self cuts: bytes at: { cut + 1 })) equals: each value ].
		self assert: (self linesOf: (bytes asArray collect: [ :byte | ByteArray with: byte ])) equals: each value ]
]

{ #category : 'tests' }
LazyWebFetchSplitTest >> testBytesThatAreNotUTF8 [
	"Each becomes one U+FFFD, as in WHATWG's UTF-8 decode, also at a cut and at the end of the body; a U+FEFF after the first line is kept"

	| replacement bytes expected |
	replacement := String with: (Character value: 16rFFFD).
	bytes := (self bytes: 'ok\n') , #[ 255 ] , (self bytes: '\ncaf') , #[ 16rC3 ] , (self bytes: '\nx\n\b\nend') , #[ 16rE2 16r9C ].
	expected := { 'ok'. replacement. 'caf' , replacement. 'x'. String with: (Character value: 16rFEFF). 'end' , replacement }.
	self assert: (self expectedLinesOf: bytes) equals: expected.
	1 to: bytes size + 1 do: [ :cut |
		self assert: (self linesOf: (self cuts: bytes at: { cut })) equals: expected ].
	self assert: (self linesOf: (bytes asArray collect: [ :byte | ByteArray with: byte ])) equals: expected
]

{ #category : 'helpers' }
LazyWebFetchSplitTest >> linesOf: pieces max: anInteger [
	"The lines of pieces with lines of at most anInteger bytes, by push and by pull, which must agree: the lines, or the lines before a LazyWebFetchLineTooLong and that error's maxBytes; the body is closed once by each"

	| results |
	results := #( #push #pull ) collect: [ :way |
		| stream sequence seen failure |
		stream := LazyWebFetchPieces on: pieces.
		sequence := LazyWebFetchBody new setSource: (LazyWebFetchLines on: stream maxLineBytes: anInteger) selector: 'lazyLinesMaxBytes:'.
		seen := OrderedCollection new.
		failure := nil.
		way = #push
			ifTrue: [ [ sequence do: [ :each | seen add: each ] ] on: LazyWebFetchLineTooLong do: [ :error | failure := error maxBytes ] ]
			ifFalse: [
				| cursor |
				cursor := sequence cursor.
				[ [ cursor atEnd ] whileFalse: [ seen add: cursor next ] ] on: LazyWebFetchLineTooLong do: [ :error | failure := error maxBytes ].
				cursor close ].
		self assert: stream closeCount equals: 1.
		failure ifNil: [ seen asArray ] ifNotNil: [ seen asArray -> failure ] ].
	self assert: results last equals: results first.
	^ results first
]

{ #category : 'tests' }
LazyWebFetchSplitTest >> testLineTooLongAtEveryCut [
	"A line of more than the limit (bytes before its LF, its CR and a byte order mark too) signals LazyWebFetchLineTooLong after the lines before it, wherever the cuts are; a line of the limit passes"

	{
		'ab\n12345\nxyz' -> #( 'ab' '12345' 'xyz' ).
		'ab\n12345' -> #( 'ab' '12345' ).
		'ab\ncd\n123456\nok\n' -> (#( 'ab' 'cd' ) -> 5).
		'ab\n123456' -> (#( 'ab' ) -> 5).
		'1234\r\nx' -> #( '1234' 'x' ).
		'12345\r\nx' -> (#(  ) -> 5).
		'\b12\nx' -> #( '12' 'x' ).
		'\b123\nx' -> (#(  ) -> 5) } do: [ :each |
		| bytes |
		bytes := self bytes: each key.
		self assert: (self linesOf: { bytes } max: 5) equals: each value.
		1 to: bytes size + 1 do: [ :cut |
			self assert: (self linesOf: (self cuts: bytes at: { cut }) max: 5) equals: each value ].
		self assert: (self linesOf: (bytes asArray collect: [ :byte | ByteArray with: byte ]) max: 5) equals: each value ]
]

{ #category : 'tests' }
LazyWebFetchSplitTest >> testLineTooLongReadsNoFurther [
	"A body without LF that would never end: take: 1 fails once the limit is passed, without reading on, and closes the body; the default limit is 1 MiB"

	| stream pieces |
	pieces := (1 to: 1000) collect: [ :i | 'x' asByteArray ].
	stream := LazyWebFetchPieces on: pieces.
	self
		should: [ ((LazyWebFetchBody new setSource: (LazyWebFetchLines on: stream maxLineBytes: 100) selector: 'lazyLinesMaxBytes: 100') take: 1) asArray ]
		raise: LazyWebFetchLineTooLong.
	self assert: stream readCount equals: 101.
	self assert: stream closeCount equals: 1.
	self assert: (LazyWebFetchLines on: stream) maxLineBytes equals: 1048576.
	self should: [ LazyWebFetchLines on: stream maxLineBytes: 0 ] raise: LazyError.
	self should: [ LazyWebFetchLines on: stream maxLineBytes: nil ] raise: LazyError
]

{ #category : 'tests' }
LazyWebFetchSplitTest >> testCloseEndsTheLines [
	"After close, nextBatch answers nil, also when a line beyond the limit was read (it signalled LazyWebFetchLineTooLong before), and the buffer of a long line is given back"

	| source big |
	source := LazyWebFetchLines on: (LazyWebFetchPieces on: { (self bytes: 'ab\n') , (ByteArray new: 20 withAll: $x asInteger) }) maxLineBytes: 8.
	self assert: ((LazySequence fromBatchSource: source) take: 1) asArray equals: #( 'ab' ).
	self assert: source isClosed.
	self assert: source nextBatch isNil.
	self assert: source nextBatch isNil.
	big := ByteArray new: 700000 withAll: $x asInteger.
	source := LazyWebFetchLines on: ((LazyWebFetchPieces on: (self cuts: (self bytes: 'a\n') , big at: (2 to: 700002 by: 100000) asArray)) failAtEnd; yourself).
	self assert: source nextBatch equals: #( 'a' ).
	self should: [ source nextBatch ] raise: Error.
	self assert: (source instVarNamed: #partial) originalContents size > 65536.
	source close.
	self assert: (source instVarNamed: #partial) originalContents size <= 65536.
	self assert: source nextBatch isNil
]

{ #category : 'tests' }
LazyWebFetchSplitTest >> testLongLineGivesItsBufferBack [
	"The bytes of a line that spans chunks wait in a buffer that grows with them; after a long line it is given back"

	| source cursor line |
	line := ByteArray new: 100000 withAll: $x asInteger.
	source := LazyWebFetchLines on: (LazyWebFetchPieces on: (self cuts: line , (self bytes: '\nend\nmore') at: (1001 to: 100001 by: 1000) asArray)).
	cursor := (LazyWebFetchBody new setSource: source selector: 'lazyLines') cursor.
	self assert: cursor next equals: line asString.
	self assert: (source instVarNamed: #partial) originalContents size <= 65536.
	self assert: cursor next equals: 'end'.
	self assert: cursor next equals: 'more'.
	self assert: cursor next isNil
]

{ #category : 'tests' }
LazyWebFetchSplitTest >> testLinesAtEveryCut [
	"One cut at every position of the body: inside the byte order mark, between a CR and its LF, inside each byte of the characters of 2, 3 and 4 bytes"

	| body |
	body := self class body.
	self assert: (self expectedLinesOf: body) equals: self class bodyLines.
	self assert: (self linesOf: { body }) equals: self class bodyLines.
	1 to: body size + 1 do: [ :cut |
		self assert: (self linesOf: (self cuts: body at: { cut })) equals: self class bodyLines ]
]

{ #category : 'tests' }
LazyWebFetchSplitTest >> testLinesAtEveryPairOfCuts [

	| body |
	body := self class body.
	1 to: body size do: [ :first |
		first + 1 to: body size do: [ :second |
			self assert: (self linesOf: (self cuts: body at: { first. second })) equals: self class bodyLines ] ]
]

{ #category : 'tests' }
LazyWebFetchSplitTest >> testLinesOfOneByteChunks [

	| body |
	body := self class body.
	self assert: (self linesOf: (body asArray collect: [ :each | ByteArray with: each ])) equals: self class bodyLines
]

{ #category : 'tests' }
LazyWebFetchSplitTest >> testLongLineAcrossManyChunks [
	"A line of 100000 bytes in pieces of 1000, then a short one"

	| line lines |
	line := ByteArray new: 100000 withAll: $x asInteger.
	lines := self linesOf: ((self cuts: line , (self bytes: '\r\nend') at: (1001 to: 100001 by: 1000) asArray)).
	self assert: lines size equals: 2.
	self assert: lines first equals: line asString.
	self assert: lines last equals: 'end'
]

{ #category : 'tests' }
LazyWebFetchSplitTest >> testPrintingReadsNothing [

	| stream |
	stream := LazyWebFetchPieces on: { self bytes: 'a\nb' }.
	self assert: ((self sequence: #lazyLines on: stream) collect: [ :each | each size ]) printString equals: 'a LazySequence (aWebFetchBodyStream lazyLines collect: [...])'.
	self assert: (self sequence: #lazyChunks on: stream) printString equals: 'a LazySequence (aWebFetchBodyStream lazyChunks)'.
	self assert: stream readCount equals: 0.
	self assert: stream closeCount equals: 0
]

{ #category : 'tests' }
LazyWebFetchSplitTest >> testTakeReadsNoChunkMoreAndClosesOnce [

	| stream |
	stream := LazyWebFetchPieces on: ((1 to: 10) collect: [ :i | self bytes: 'line' , i printString , '\n' ]).
	self assert: ((self sequence: #lazyLines on: stream) take: 3) asArray equals: #( 'line1' 'line2' 'line3' ).
	self assert: stream readCount equals: 3.
	self assert: stream closeCount equals: 1.
	stream := LazyWebFetchPieces on: ((1 to: 10) collect: [ :i | ByteArray with: i ]).
	self assert: ((self sequence: #lazyChunks on: stream) take: 3) asArray equals: { #[ 1 ]. #[ 2 ]. #[ 3 ] }.
	self assert: stream readCount equals: 3.
	self assert: stream closeCount equals: 1
]
