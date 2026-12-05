"webfetch-bench.st - WebFetch's eager reads of a body, and lazyChunks/lazyLines when Lazy-WebFetch is loaded

	pharo --headless X.image --no-default-preferences st --quit webfetch-bench.st

 With a server (WEB_FETCH_SERVER, or the first word of webfetch.lane in the working directory: the
 server of the lane 81 of the VM, tests/wasm/lib/fetch-http.mjs) on a VM where WebFetch is available
 (WebAssembly), the body is /n?n=<size> of that server (bytes 0..255 in turn: an LF each 256
 bytes, and lines that are mostly not UTF-8); otherwise the fake host of WebFetch's tests
 (WebFetchTestHost, of WebFetch-Tests) delivers <size> bytes of ASCII lines of 64 bytes, through the
 same WebFetchBodyStream code.  Each case reads the body of one streaming request (stream:):

   eager-upToEnd    stream upToEnd (WebFetch's own eager read)
   eager-next:      stream next: 16384 until it answers an empty ByteArray
   eager-lines      stream upToEnd, then WebFetchEventParser decodeUtf8:from:to: and lines
   lazy-chunks      stream lazyChunks inject: 0 into: [ the sizes ]   (with Lazy-WebFetch)
   lazy-lines       stream lazyLines count                             (with Lazy-WebFetch)

 Each case runs once to warm up, then LAZY_SAMPLES times (5 by default), round-robin over the cases,
 each sample after a full garbage collection; it prints the best time of each case in ms and MB/s.
 LAZY_BENCH_BYTES sets the size of the body (8388608 by default; with the fake host, a multiple of
 64), LAZY_BENCH_CASES the cases to run (names separated by spaces; all by default).  Pin it with
 taskset.  No exclamation mark in this file: the chunk reader of st would split there."

| out environment server live host body url size samples cases best request lineEnd |
out := Stdio stdout.
lineEnd := OSPlatform current lineEnding.
environment := OSEnvironment current.
server := environment at: 'WEB_FETCH_SERVER' ifAbsent: [
	'webfetch.lane' asFileReference exists
		ifTrue: [ 'webfetch.lane' asFileReference contents substrings first ]
		ifFalse: [ nil ] ].
samples := (environment at: 'LAZY_SAMPLES' ifAbsent: [ '5' ]) asNumber.
live := server notNil and: [ WebFetch isAvailable ].
size := (environment at: 'LAZY_BENCH_BYTES' ifAbsent: [ '8388608' ]) asNumber.
live
	ifTrue: [ url := server , '/n?n=' , size printString ]
	ifFalse: [
		| line |
		line := ((String new: 63 withAll: $x) , (String with: Character lf)) asByteArray.
		body := ByteArray new: size.
		0 to: size - 1 by: 64 do: [ :i | body replaceFrom: i + 1 to: i + 64 with: line startingAt: 1 ].
		host := (Smalltalk globals at: #WebFetchTestHost) new.
		WebFetchHost default: host.
		url := 'http://example.test/bench' ].
request := [ :block |
	live ifFalse: [ host enqueueStatus: 200 headers: #(  ) body: body ].
	(WebFetch request: url) stream: block ].
cases := OrderedCollection new.
cases
	add: 'eager-upToEnd' -> [ request value: [ :stream | stream upToEnd size ] ];
	add: 'eager-next:' -> [
		request value: [ :stream |
			| total chunk |
			total := 0.
			[ (chunk := stream next: 16384) isEmpty ] whileFalse: [ total := total + chunk size ].
			total ] ];
	add: 'eager-lines' -> [
		request value: [ :stream |
			| bytes |
			bytes := stream upToEnd.
			(WebFetchEventParser decodeUtf8: bytes from: 1 to: bytes size) lines size ] ].
(Smalltalk globals includesKey: #LazyWebFetchChunks) ifTrue: [
	cases
		add: 'lazy-chunks' -> [ request value: [ :stream | stream lazyChunks inject: 0 into: [ :sum :each | sum + each size ] ] ];
		add: 'lazy-lines' -> [ request value: [ :stream | stream lazyLines count ] ] ].
(environment at: 'LAZY_BENCH_CASES' ifAbsent: [ nil ]) ifNotNil: [ :names |
	| chosen |
	chosen := names substrings: ' '.
	cases := cases select: [ :each | chosen includes: each key ] ].
out nextPutAll: 'webfetch-bench: ' , (live ifTrue: [ url ] ifFalse: [ 'WebFetchTestHost, ' , size printString , ' bytes of 64-byte lines' ]) , ', best of ' , samples printString; nextPutAll: lineEnd.
best := Dictionary new.
cases do: [ :each | out nextPutAll: each key , ' answers ' , each value value printString; nextPutAll: lineEnd; flush ].
samples timesRepeat: [
	cases do: [ :each |
		| start us |
		Smalltalk garbageCollect.
		start := Time microsecondClockValue.
		each value value.
		us := Time microsecondClockValue - start.
		best at: each key put: ((best at: each key ifAbsent: [ us ]) min: us) ] ].
cases do: [ :each |
	| us |
	us := best at: each key.
	out
		nextPutAll: ((each key , '                ') first: 16);
		nextPutAll: ((us / 1000.0) printShowingDecimalPlaces: 2);
		nextPutAll: ' ms, ';
		nextPutAll: ((size / us) printShowingDecimalPlaces: 1);
		nextPutAll: ' MB/s';
		nextPutAll: lineEnd ].
out flush.
Smalltalk quitPrimitive
