"
I check `lazyChunks` and `lazyLines` of `WebFetchBodyStream` with the fake host of WebFetch's tests (`WebFetchTestHost`, installed by `WebFetchTestCase`), natively as on WebAssembly: the chunks are the reads (at most the window of the call, at most 16 KiB); the lines are the same at every chunk size; the end of the body finishes the call, while `take: 3` closes the stream and aborts the call (before it hands out the third element, by pull); a forked reader waits on the semaphore of its call, and makes no call to the host while it waits (no polling), while other processes and another reader run; in an FFI callback a read that would wait signals `WebFetchInCallback` (a terminal then aborts the call; a cursor stays open and reads on after the callback), and bytes that are there are read; an error of the body comes after the lines before it; terminating a waiting reader aborts the call; a body is read once and its request never made again; the sequences read from where the stream is; after a restart a cursor ends with WebFetchSessionEnded. The tearDown of `WebFetchTestCase` checks that no call stays open.
"
Class {
	#name : 'LazyWebFetchTest',
	#superclass : 'WebFetchTestCase',
	#category : 'Lazy-WebFetch-Tests',
	#package : 'Lazy-WebFetch-Tests'
}

{ #category : 'helpers' }
LazyWebFetchTest >> callOf: aBodyStream [

	^ aBodyStream instVarNamed: #call
]

{ #category : 'helpers' }
LazyWebFetchTest >> openPending: path [
	"A WebFetchBodyStream whose head came and whose body the test pushes by hand (host pushBytes:for:, host finish:)"

	| call |
	host enqueuePending.
	call := (WebFetch request: 'http://example.test/' , path) startWithWindow: WebFetchCall defaultStreamWindow.
	host deliverHeadFor: host lastId status: 200 reason: 'OK' url: 'http://example.test/' , path type: 'basic' redirected: false headers: #(  ).
	^ WebFetchBodyStream on: call response: call waitForHead
]

{ #category : 'helpers' }
LazyWebFetchTest >> openScripted: aByteArray window: anInteger [
	"A WebFetchBodyStream on a call with a window of anInteger bytes, whose body the host delivers as fast as the window lets it: each read gets at most anInteger bytes"

	| call |
	host enqueueStatus: 200 headers: #(  ) body: aByteArray.
	call := (WebFetch request: 'http://example.test/w' , anInteger printString) startWithWindow: anInteger.
	^ WebFetchBodyStream on: call response: call waitForHead
]

{ #category : 'helpers' }
LazyWebFetchTest >> semaphoreOf: aBodyStream [

	^ (self callOf: aBodyStream) instVarNamed: #semaphore
]

{ #category : 'helpers' }
LazyWebFetchTest >> waitUntilWaiting: aProcess on: aBodyStream [
	"Wait until aProcess waits on the semaphore of the call of aBodyStream"

	self assert: (self waitUntil: [ aProcess suspendingList == (self semaphoreOf: aBodyStream) ])
]

{ #category : 'tests' }
LazyWebFetchTest >> testChunksAreTheReads [
	"Each chunk is one read: at most the window of the call, at most 16 KiB; the end of the body finishes the call"

	| bytes |
	bytes := ((1 to: 1000) collect: [ :i | i \\ 256 ]) asByteArray.
	#( 1 7 100 999 1000 5000 ) do: [ :window |
		| stream chunks |
		stream := self openScripted: bytes window: window.
		chunks := stream lazyChunks asArray.
		self assert: (chunks inject: #[  ] into: [ :all :each | all , each ]) equals: bytes.
		self assert: (chunks allSatisfy: [ :each | each class == ByteArray and: [ each size between: 1 and: window ] ]).
		self assert: chunks size equals: (1000 / window) ceiling.
		self assert: (self callOf: stream) recordedState equals: 3.
		self assert: (self callOf: stream) error isNil.
		self assert: host openCount equals: 0 ].
	host enqueueStatus: 200 headers: #(  ) body: (ByteArray new: 40000 withAll: 1).
	self
		assert: ((WebFetch request: 'http://example.test/big') stream: [ :stream | (stream lazyChunks collect: [ :each | each size ]) asArray ])
		equals: #( 16384 16384 7232 )
]

{ #category : 'tests' }
LazyWebFetchTest >> testEndFinishesAndReadsFromWhereTheStreamIs [

	| stream |
	stream := self openScripted: 'xyz' asByteArray , #[ 10 ] , 'ab' asByteArray , #[ 10 ] window: 1000.
	self assert: stream next equals: $x asInteger.
	self assert: stream lazyLines asArray equals: #( 'yz' 'ab' ).
	self assert: (self callOf: stream) recordedState equals: 3.
	stream := self openScripted: 'xyz' asByteArray window: 2.
	self assert: stream next equals: $x asInteger.
	self assert: (stream lazyChunks collect: [ :each | each asString ]) asArray equals: #( 'y' 'z' ).
	self assert: host openCount equals: 0
]

{ #category : 'tests' }
LazyWebFetchTest >> testErrorOfTheBodyAfterTheLinesBefore [

	| stream id seen |
	stream := self openPending: 'cut'.
	id := host lastId.
	host pushBytes: 'a' asByteArray , #[ 10 ] , 'b' asByteArray , #[ 10 ] , 'cut short' asByteArray for: id.
	seen := OrderedCollection new.
	self
		should: [
			(stream lazyLines tap: [ :line | line = 'b' ifTrue: [ host fail: id kind: #body message: 'cut' ] ])
				do: [ :line | seen add: line ] ]
		raise: WebFetchNetworkError.
	self assert: seen asArray equals: #( 'a' 'b' ).
	self assert: host openCount equals: 0
]

{ #category : 'tests' }
LazyWebFetchTest >> testForkedReaderWaitsOnItsSemaphoreWithoutPolling [
	"A reader forked at the priority of the test waits inside nextBatch on the semaphore of its call: no call to the host while it waits, and the test's process runs"

	| stream id reader lines calls ticks |
	stream := self openPending: 'fork'.
	id := host lastId.
	reader := [ lines := stream lazyLines asArray ] forkAt: Processor activePriority.
	self waitUntilWaiting: reader on: stream.
	calls := host hostCalls.
	ticks := 0.
	10 timesRepeat: [
		(Delay forMilliseconds: 10) wait.
		ticks := ticks + 1 ].
	self assert: ticks equals: 10.
	self assert: host hostCalls equals: calls.
	self assert: reader suspendingList identicalTo: (self semaphoreOf: stream).
	host pushBytes: 'one' asByteArray , #[ 10 ] , 'tw' asByteArray for: id.
	self waitUntilWaiting: reader on: stream.
	self assert: lines isNil.
	host pushBytes: 'o' asByteArray , #[ 10 ] for: id.
	host finish: id.
	self assert: (self waitUntil: [ lines notNil ]).
	self assert: lines equals: #( 'one' 'two' ).
	self assert: host openCount equals: 0
]

{ #category : 'tests' }
LazyWebFetchTest >> testRefusedInACallback [
	"In an FFI callback, a read that would wait signals WebFetchInCallback; bytes that are there are read"

	| stream cursor |
	"a terminal unwinds and aborts the call"
	stream := self openPending: 'callback-push'.
	self inCallback: [ self should: [ stream lazyChunks asArray ] raise: WebFetchInCallback ].
	self assert: (self callOf: stream) isClosed.
	self assert: host openCount equals: 0.
	"a cursor stays open, as the call does, and reads on after the callback"
	stream := self openPending: 'callback-pull'.
	host pushBytes: 'a' asByteArray , #[ 10 ] , 'b' asByteArray , #[ 13 10 ] , 'c' asByteArray for: host lastId.
	cursor := stream lazyLines cursor.
	self inCallback: [
		self assert: cursor next equals: 'a'.
		self assert: cursor next equals: 'b'.
		self should: [ cursor next ] raise: WebFetchInCallback.
		self should: [ cursor next ] raise: WebFetchInCallback ].
	self assert: host openCount equals: 1.
	self deny: (self callOf: stream) isClosed.
	host pushBytes: #[ 10 ] , 'd' asByteArray for: host lastId.
	host finish: host lastId.
	self assert: cursor next equals: 'c'.
	self assert: cursor next equals: 'd'.
	self assert: cursor next isNil.
	self assert: (self callOf: stream) recordedState equals: 3.
	self assert: host openCount equals: 0
]

{ #category : 'tests' }
LazyWebFetchTest >> testLinesAtEveryChunkSize [
	"The body of LazyWebFetchSplitTest, read through the host with a window of every size from 1 byte to the whole body"

	| body |
	body := LazyWebFetchSplitTest body.
	1 to: body size do: [ :window |
		| stream |
		stream := self openScripted: body window: window.
		self assert: stream lazyLines asArray equals: LazyWebFetchSplitTest bodyLines.
		self assert: (self callOf: stream) recordedState equals: 3 ].
	host enqueueStatus: 200 headers: #(  ) body: body.
	self
		assert: ((WebFetch request: 'http://example.test/block') stream: [ :stream | (stream lazyLines collect: [ :each | each size ]) asArray ])
		equals: (LazyWebFetchSplitTest bodyLines collect: [ :each | each size ]).
	self assert: host openCount equals: 0
]

{ #category : 'tests' }
LazyWebFetchTest >> testLineTooLongAbortsTheCall [
	"lazyLinesMaxBytes: through the host: the lines before a line that is too long, then LazyWebFetchLineTooLong, and the call is aborted"

	| stream seen lines |
	stream := self openScripted: 'ab' asByteArray , #[ 10 ] , (ByteArray new: 200 withAll: $x asInteger) , #[ 10 ] , 'cd' asByteArray window: 7.
	lines := stream lazyLinesMaxBytes: 50.
	self assert: lines printString equals: 'a LazySequence (aWebFetchBodyStream lazyLinesMaxBytes: 50)'.
	seen := OrderedCollection new.
	self should: [ lines do: [ :each | seen add: each ] ] raise: LazyWebFetchLineTooLong.
	self assert: seen asArray equals: #( 'ab' ).
	self assert: (self callOf: stream) isClosed.
	self assert: (self callOf: stream) error class equals: WebFetchAborted.
	self assert: host openCount equals: 0.
	stream := self openScripted: 'ab' asByteArray , #[ 10 ] , (ByteArray new: 50 withAll: $x asInteger) window: 7.
	self assert: ((stream lazyLinesMaxBytes: 50) collect: [ :each | each size ]) asArray equals: #( 2 50 ).
	self should: [ stream lazyLinesMaxBytes: 0 ] raise: LazyError.
	self assert: host openCount equals: 0
]

{ #category : 'tests' }
LazyWebFetchTest >> testOnceOnlyNeverReissued [

	| stream lines chunks |
	stream := self openScripted: 'a' asByteArray , #[ 10 ] , 'b' asByteArray window: 1000.
	lines := stream lazyLines.
	self assert: lines asArray equals: #( 'a' 'b' ).
	self should: [ lines asArray ] raise: LazyAlreadyConsumed.
	self assert: host requests size equals: 1.
	stream := self openScripted: 'xy' asByteArray window: 1.
	chunks := stream lazyChunks.
	self deny: chunks isEmpty.
	self should: [ chunks asArray ] raise: LazyAlreadyConsumed.
	self assert: host requests size equals: 2.
	self assert: host openCount equals: 0
]

{ #category : 'tests' }
LazyWebFetchTest >> testRestartEndsTheSequence [
	"After a save and a restart, simulated as WebFetch's own lifecycle test does (another session, the host's handle lost, WebFetchCall startUp: true), a cursor answers the lines it holds, then its next read signals WebFetchSessionEnded, WebFetch's error for a call of an ended session; the call is closed, and closing the cursor does nothing more"

	| stream id call cursor |
	stream := self openPending: 'restart'.
	id := host lastId.
	call := self callOf: stream.
	host pushBytes: 'one' asByteArray , #[ 10 ] , 'two' asByteArray , #[ 10 ] , 'thr' asByteArray for: id.
	cursor := stream lazyLines cursor.
	self assert: cursor next equals: 'one'.
	call session: Object new.
	Smalltalk unregisterExternalObject: call semaphore.
	host close: id.
	WebFetchCall startUp: true.
	self assert: cursor next equals: 'two'.
	self should: [ cursor next ] raise: WebFetchSessionEnded.
	self assert: call isClosed.
	self assert: call error class equals: WebFetchSessionEnded.
	cursor close.
	self assert: cursor isClosed.
	self assert: host openCount equals: 0
]

{ #category : 'tests' }
LazyWebFetchTest >> testTakeThreeClosesAndAbortsTheCall [

	| stream cursor |
	"push: the lines of a body that goes on"
	stream := self openPending: 'take-lines'.
	host pushBytes: ('1 2 3 4 5 6 7 8 9 10 ' copyReplaceAll: ' ' with: (String with: Character lf)) asByteArray for: host lastId.
	self assert: (stream lazyLines take: 3) asArray equals: #( '1' '2' '3' ).
	self assert: (self callOf: stream) isClosed.
	self assert: (self callOf: stream) error class equals: WebFetchAborted.
	self assert: host openCount equals: 0.
	self assert: host closedCount equals: 1.
	self should: [ stream next ] raise: WebFetchAborted.
	"push: chunks, one byte each"
	stream := self openScripted: 'abcdefgh' asByteArray window: 1.
	self assert: (stream lazyChunks take: 3) asArray equals: { 'a' asByteArray. 'b' asByteArray. 'c' asByteArray }.
	self assert: (self callOf: stream) isClosed.
	self assert: host closedCount equals: 2.
	"pull: closed before the third element is handed out"
	stream := self openScripted: 'abcdefgh' asByteArray window: 1.
	cursor := (stream lazyChunks take: 3) cursor.
	cursor next; next.
	self deny: (self callOf: stream) isClosed.
	self assert: cursor next equals: 'c' asByteArray.
	self assert: (self callOf: stream) isClosed.
	self assert: cursor next isNil.
	"inside stream:, which closes the stream once more: nothing more happens"
	host enqueueStatus: 200 headers: #(  ) body: ('1 2 3 4 ' copyReplaceAll: ' ' with: (String with: Character lf)).
	self
		assert: ((WebFetch request: 'http://example.test/take-block') stream: [ :each | (each lazyLines take: 2) asArray ])
		equals: #( '1' '2' ).
	self assert: host closedCount equals: 4.
	self assert: host openCount equals: 0
]

{ #category : 'tests' }
LazyWebFetchTest >> testTerminateWhileWaitingAbortsTheCall [

	| stream reader |
	stream := self openPending: 'terminate'.
	reader := [ stream lazyLines do: [ :each | ] ] forkAt: Processor activePriority.
	self waitUntilWaiting: reader on: stream.
	reader terminate.
	self assert: (self waitUntil: [ host openCount = 0 ]).
	self assert: (self callOf: stream) isClosed
]

{ #category : 'tests' }
LazyWebFetchTest >> testTwoReadersEachWaitWhileTheOtherRuns [
	"Two forked readers, each on its own call: the second gets its lines and ends while the first still waits"

	| first second idFirst idSecond firstReader secondReader firstLines secondLines |
	first := self openPending: 'first'.
	idFirst := host lastId.
	second := self openPending: 'second'.
	idSecond := host lastId.
	firstReader := [ firstLines := first lazyLines asArray ] forkAt: Processor activePriority.
	secondReader := [ secondLines := second lazyLines asArray ] forkAt: Processor activePriority.
	self waitUntilWaiting: firstReader on: first.
	self waitUntilWaiting: secondReader on: second.
	host pushBytes: 'two' asByteArray , #[ 10 ] for: idSecond.
	host finish: idSecond.
	self assert: (self waitUntil: [ secondLines notNil ]).
	self assert: secondLines equals: #( 'two' ).
	self assert: firstLines isNil.
	self assert: firstReader suspendingList identicalTo: (self semaphoreOf: first).
	host pushBytes: 'one' asByteArray for: idFirst.
	host finish: idFirst.
	self assert: (self waitUntil: [ firstLines notNil ]).
	self assert: firstLines equals: #( 'one' ).
	self assert: host openCount equals: 0
]
