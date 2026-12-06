"webfetch-callback.st - Lazy-WebFetch while a real FFI callback runs

	WEB_FETCH_SERVER=http://127.0.0.1:<port> pharo --headless X.image --no-default-preferences st --quit webfetch-callback.st

 On a WebAssembly VM with the FFI and the WebFetch plugin, in an image with Lazy-WebFetch (see
 webfetch-lane.sh, which runs it), against the server of the lane 81 of the VM
 (tests/wasm/lib/fetch-http.mjs): its URL is WEB_FETCH_SERVER, or the first word of the file
 webfetch.lane of the working directory.  The callback is the comparison of qsort, as in
 web-fetch.st's tests/callback-webfetch.st.  Checks:

 - a cursor of lazyChunks reads the chunk that is there in the callback, then a read that would
   wait signals WebFetchInCallback and leaves the call open; after the callback it reads the rest;
 - a cursor of lazyLines keeps the start of a line that it read in the callback when a read that
   would wait is refused, and the call open; after the callback it reads the whole line;
 - a terminal of lazyLines in the callback signals WebFetchInCallback, and its unwinding aborts the
   call: the server sees the request closed;
 - bytes that are there already are read in the callback;
 - another process whose lazy pipeline begins to wait during a callback gets its lines after it;
 - another process's lazy pipeline that waits while callbacks come and go gets every byte;
 - no call is left open.

 It prints each check that fails, then 'lazy callback: <passed> of <all>'.  No exclamation mark
 in this file: the chunk reader of st would split there."

| out environment base inCallback got passed all check open stream cursor done read tag closedFor |
out := [ :text | Stdio stdout nextPutAll: text; nextPutAll: OSPlatform current lineEnding; flush ].
environment := OSEnvironment current.
base := environment at: 'WEB_FETCH_SERVER' ifAbsent: [ 'webfetch.lane' asFileReference contents substrings first ].
((FFILibrary << #LazyWebFetchLibC) package: 'LazyWebFetchCallback') install.
(Smalltalk globals at: #LazyWebFetchLibC) compile: 'unixLibraryName
	^ ''libc.so.6'''.
((Object << #LazyWebFetchQsort) package: 'LazyWebFetchCallback') install.
(Smalltalk globals at: #LazyWebFetchQsort) compile: 'qsort: base count: n size: s with: c
	^ self ffiCall: #(void qsort(ByteArray base, size_t n, size_t s, FFICallback c)) library: LazyWebFetchLibC'.
inCallback := [ :block |
	(Smalltalk globals at: #LazyWebFetchQsort) new
		qsort: (ByteArray new: 8)
		count: 2
		size: 4
		with: (FFICallback signature: #( int #( void * a #, void * b ) ) block: [ :a :b | block value. 0 ]) ].
passed := all := 0.
check := [ :name :value :expected |
	all := all + 1.
	value = expected
		ifTrue: [ passed := passed + 1 ]
		ifFalse: [ out value: name , ': ' , value printString ] ].
got := [ :block | [ block value ] on: Error do: [ :error | error class name asString ] ].
open := [ :path |
	| call |
	call := (WebFetch request: base , path) startWithWindow: WebFetchCall defaultStreamWindow.
	WebFetchBodyStream on: call response: call waitForHead ].
closedFor := [ :aTag |
	| count deadline |
	deadline := Time millisecondClockValue + 3000.
	[
		count := (((STONJSON fromString: (WebFetch get: base , '/_stats?tag=' , aTag) contents) at: 'requests')
			select: [ :each | each at: 'closed' ]) size.
		count = 0 and: [ Time millisecondClockValue < deadline ] ] whileTrue: [ (Delay forMilliseconds: 30) wait ].
	count ].

"a cursor in the callback: the chunk that is there (the head of /dribble comes with its first tick),
 then a read that would wait (the next tick comes 300 ms later): refused, the call stays open, and the
 cursor reads on after the callback"
stream := open value: '/dribble?ticks=3&ms=300'.
cursor := stream lazyChunks cursor.
inCallback value: [ read := { got value: [ cursor next asString ]. got value: [ cursor next ] } ].
check value: 'cursor next in the callback' value: read value: #( 'tick0' 'WebFetchInCallback' ).
check value: 'the call open after the refusal' value: (stream instVarNamed: #call) isClosed value: false.
read := got value: [ cursor upToEnd inject: '' into: [ :text :each | text , each asString ] ].
check value: 'the cursor after the callback' value: read value: 'tick1tick2'.

"a lines cursor in the callback: the first tick (no LF) waits in the cursor's partial line, the read that
 would wait for the next tick is refused, the call stays open; after the callback the line is whole"
stream := open value: '/dribble?ticks=3&ms=300'.
cursor := stream lazyLines cursor.
inCallback value: [ read := got value: [ cursor next ] ].
check value: 'lines cursor next in the callback' value: read value: 'WebFetchInCallback'.
check value: 'the call open after the refusal of a line' value: (stream instVarNamed: #call) isClosed value: false.
read := got value: [ { cursor next. cursor next } ].
check value: 'the lines cursor after the callback' value: read value: #( 'tick0tick1tick2' nil ).

"a terminal in the callback: refused, and its unwinding aborts the call"
tag := 'lazy-callback-' , Time microsecondClockValue printString , '-'.
stream := open value: '/dribble?ticks=3&ms=300&tag=' , tag.
inCallback value: [ read := got value: [ stream lazyLines asArray ] ].
check value: 'lazyLines asArray in the callback' value: read value: 'WebFetchInCallback'.
check value: 'the call aborted by the terminal' value: (stream instVarNamed: #call) isClosed value: true.
check value: 'the request closed at the server' value: (closedFor value: tag) value: 1.

"bytes that are there are read in the callback"
stream := open value: '/hello'.
check value: 'the bytes of /hello came' value: (stream waitTimeout: 5 seconds) value: true.
cursor := stream lazyChunks cursor.
inCallback value: [ read := got value: [ cursor next asString ] ].
check value: 'a chunk that is there, in the callback' value: read value: 'hello'.
cursor close.

"another process that begins to wait during a callback"
done := Semaphore new.
read := 'nothing'.
[
	(Delay forMilliseconds: 20) wait.
	read := got value: [ (WebFetch request: base , '/dribble?ticks=3&ms=20') stream: [ :each | each lazyLines asArray ] ].
	done signal ] fork.
inCallback value: [ (Delay forMilliseconds: 100) wait ].
done waitTimeoutSeconds: 5.
check value: 'lazyLines of another process' value: read value: #( 'tick0tick1tick2' ).

"another process that waits while callbacks come and go"
done := false.
read := 'nothing'.
[
	read := got value: [
		(WebFetch request: base , '/dribble?ticks=10&ms=50') stream: [ :each |
			each lazyChunks inject: 0 into: [ :sum :chunk | sum + chunk size ] ] ].
	done := true ] fork.
1 to: 200 do: [ :i |
	done ifFalse: [
		inCallback value: [ (Delay forMilliseconds: 10) wait ].
		(Delay forMilliseconds: 10) wait ] ].
check value: 'lazyChunks while callbacks come and go' value: read value: 50.
check value: 'no call open' value: WebFetchCall openCount value: 0.
out value: 'lazy callback: ' , passed printString , ' of ' , all printString
