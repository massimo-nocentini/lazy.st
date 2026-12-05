"
I check `lazyChunks` and `lazyLines` against the live server of WebFetch's tests (`tests/wasm/lib/fetch-http.mjs` of the VM, as `WebFetchLiveTest`, whose server and helpers I share), on a WebAssembly VM with the WebFetch plugin; elsewhere, or without a server, my tests are skipped. The lines of an event stream that the server cuts inside a CR LF and inside a character come whole; `take: 3` of a body that never ends closes the stream and the server sees the request closed; a forked reader waits for the slow chunks of the server while the process of the test runs (on WebAssembly the wait returns to the event loop: without it no chunk would come), and two readers wait at once; 3 MB come in chunks of at most 16 KiB.
"
Class {
	#name : 'LazyWebFetchLiveTest',
	#superclass : 'WebFetchLiveTest',
	#category : 'Lazy-WebFetch-Tests',
	#package : 'Lazy-WebFetch-Tests'
}

{ #category : 'helpers' }
LazyWebFetchLiveTest >> eventLinesOf: count [
	"The lines of the events of /sse (conn 0), after its comment"

	| unicode |
	unicode := 'data: caf' , (String with: (Character value: 16rE9)) , ' ' , (String with: (Character value: 16r2713)) , ' ' , (String with: (Character value: 16r1F642)).
	^ (Array with: ': conn 0') , ((1 to: count) flatCollect: [ :k |
		{ 'id: ' , k printString. 'event: tick'. 'data: {"k":' , k printString , ',"conn":0,"last":""}'. unicode. '' } ]) asArray
]

{ #category : 'tests' }
LazyWebFetchLiveTest >> testLinesCutInsideCharactersAndLineEnds [
	"split=1 writes each event in two pieces, ms/2 apart, cut between the CR and the LF of a line or inside the 2 bytes of the é; bom=1 puts a byte order mark first"

	| base |
	base := self baseUrl.
	#( 'eol=crlf&split=1&bom=1' 'eol=lf&split=1' 'eol=crlf&utf8=1' ) do: [ :query |
		| tag lines chunks |
		tag := self tagFor: 'lazy-lines'.
		lines := (WebFetch request: base , '/sse?key=' , tag , '&n=4&ms=20&' , query) stream: [ :stream | stream lazyLines asArray ].
		self assert: lines equals: (self eventLinesOf: 4).
		tag := self tagFor: 'lazy-chunks'.
		chunks := (WebFetch request: base , '/sse?key=' , tag , '&n=4&ms=20&' , query) stream: [ :stream | stream lazyChunks asArray ].
		self assert: chunks size >= 2.
		self assert: (chunks allSatisfy: [ :each | each class == ByteArray and: [ each size between: 1 and: 16384 ] ]) ].
	self assert: WebFetchCall openCount equals: 0
]

{ #category : 'tests' }
LazyWebFetchLiveTest >> testReadersWaitWhileOthersRun [
	"A forked reader waits for the chunks of /dribble (one each 40 ms) while this process runs; a second reader ends first while the first still waits"

	| base slow fast ticks done order |
	base := self baseUrl.
	order := OrderedCollection new.
	done := Semaphore new.
	[
		slow := (WebFetch request: base , '/dribble?ticks=5&ms=40&tag=' , (self tagFor: 'lazy-slow'))
			stream: [ :stream | stream lazyChunks asArray ].
		order add: #slow.
		done signal ] forkAt: Processor activePriority.
	[
		fast := (WebFetch request: base , '/dribble?ticks=2&ms=10&tag=' , (self tagFor: 'lazy-fast'))
			stream: [ :stream | (stream lazyLines collect: [ :each | each size ]) asArray ].
		order add: #fast.
		done signal ] forkAt: Processor activePriority.
	ticks := 0.
	[ order size < 2 and: [ ticks < 1000 ] ] whileTrue: [
		(Delay forMilliseconds: 5) wait.
		ticks := ticks + 1 ].
	self assert: order asArray equals: #( #fast #slow ).
	self assert: ticks >= 10.
	self assert: fast equals: #( 10 ).
	self assert: (slow inject: '' into: [ :all :each | all , each asString ]) equals: 'tick0tick1tick2tick3tick4'.
	self assert: slow size >= 2.
	self assert: WebFetchCall openCount equals: 0
]

{ #category : 'tests' }
LazyWebFetchLiveTest >> testTakeThreeClosesTheRequest [
	"take: 3 of a body that never ends: the server sees the request closed"

	| base tag chunks lines |
	base := self baseUrl.
	tag := self tagFor: 'lazy-endless'.
	chunks := (WebFetch request: base , '/endless?tag=' , tag) stream: [ :stream | (stream lazyChunks take: 3) asArray ].
	self assert: chunks size equals: 3.
	self assert: (chunks allSatisfy: [ :each | each size between: 1 and: 16384 ]).
	self verifyPatternBytes: chunks first.
	self waitUntilClosedCountForTag: tag atLeast: 1.
	tag := self tagFor: 'lazy-hang'.
	lines := (WebFetch request: base , '/sse?key=' , tag , '&n=1&ms=10&end=hang') stream: [ :stream | (stream lazyLines take: 3) asArray ].
	self assert: lines equals: #( ': conn 0' 'id: 1' 'event: tick' ).
	self waitUntilClosedCountForTag: tag atLeast: 1.
	self assert: WebFetchCall openCount equals: 0
]

{ #category : 'tests' }
LazyWebFetchLiveTest >> testThreeMegabytesInChunks [

	| base total offset |
	base := self baseUrl.
	total := 0.
	offset := 0.
	(WebFetch request: base , '/n?n=3000000') stream: [ :stream |
		stream lazyChunks do: [ :chunk |
			self assert: (chunk size between: 1 and: 16384).
			1 to: chunk size do: [ :i | (chunk at: i) = (offset + i - 1 bitAnd: 255) ifFalse: [ self fail: 'byte ' , (offset + i) printString ] ].
			offset := offset + chunk size ] ].
	self assert: offset equals: 3000000.
	self assert: WebFetchCall openCount equals: 0
]
