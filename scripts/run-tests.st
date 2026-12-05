"run-tests.st - run the test classes of the Lazy test packages in an image where load.st loaded them.

	LAZY_TEST_PACKAGES='Lazy-Tests' pharo --headless X.image --no-default-preferences st --quit run-tests.st

LAZY_TEST_PACKAGES  the packages, separated by spaces (by default every loaded package whose name
                    begins with Lazy and ends with Tests)

It prints, for each package,

	<package>: <run> run, <passed> passed, <failures> failures, <errors> errors, <skipped> skipped, <seconds> s

then 'failed <Class>>#<selector>' or 'error <Class>>#<selector> <description>' for each test that
did not pass, 'skipped <Class>>#<selector>' for each test that skipped itself (the live tests of
Lazy-WebFetch-Tests off WebAssembly or without a server), and 'Lazy tests: PASS' or 'Lazy tests:
FAIL', and exits with status 1 when a test did not pass or no test ran.

The live tests of Lazy-WebFetch-Tests (LazyWebFetchLiveTest, a WebFetchLiveTest) take their server
from WEB_FETCH_SERVER in the environment or, as web-fetch.st's run-webfetch.st does, from the first
word of the file webfetch.lane in the working directory (scripts/webfetch-lane.sh writes both).  The SUnit runner is called directly (not the test command line handler),
so the file runs the same way on the native VMs and on the WebAssembly VM of node.  No exclamation
mark in this file: the chunk reader of st would split there."

| environment out lineEnd names packages failed total |
environment := OSEnvironment current.
out := Stdio stdout.
lineEnd := OSPlatform current lineEnding.
names := environment at: 'LAZY_TEST_PACKAGES' ifAbsent: [ '' ].
packages := names isEmpty
	ifTrue: [ (PackageOrganizer default packageNames select: [ :each |
		(each = 'Lazy' or: [ each beginsWith: 'Lazy-' ]) and: [ each endsWith: 'Tests' ] ]) asSortedCollection asArray ]
	ifFalse: [ (names substrings: ' ') asArray ].
(environment at: 'WEB_FETCH_SERVER' ifAbsent: [ nil ]) ifNil: [
	'webfetch.lane' asFileReference exists ifTrue: [
		Smalltalk globals at: #WebFetchLiveTest ifPresent: [ :live |
			live server: 'webfetch.lane' asFileReference contents substrings first ] ] ].
failed := false.
total := 0.
packages do: [ :name |
	| classes result started seconds |
	classes := (name asPackage definedClasses select: [ :each |
		(each inheritsFrom: TestCase) and: [ each isAbstract not ] ]) asSortedCollection: [ :a :b | a name <= b name ].
	result := TestResult new.
	started := Time millisecondClockValue.
	classes do: [ :each | each suite run: result ].
	seconds := (Time millisecondClockValue - started) / 1000.0.
	total := total + result runCount.
	out
		nextPutAll: name; nextPutAll: ': ';
		print: result runCount; nextPutAll: ' run, ';
		print: result runCount - result failures size - result errors size - result skipped size; nextPutAll: ' passed, ';
		print: result failures size; nextPutAll: ' failures, ';
		print: result errors size; nextPutAll: ' errors, ';
		print: result skipped size; nextPutAll: ' skipped, ';
		print: (seconds roundTo: 0.01); nextPutAll: ' s'; nextPutAll: lineEnd.
	result failures do: [ :each |
		out nextPutAll: 'failed '; nextPutAll: each class name; nextPutAll: '>>#'; nextPutAll: each selector; nextPutAll: lineEnd ].
	result errors do: [ :each |
		out nextPutAll: 'error '; nextPutAll: each class name; nextPutAll: '>>#'; nextPutAll: each selector; nextPutAll: lineEnd ].
	result skipped do: [ :each |
		out nextPutAll: 'skipped '; nextPutAll: each class name; nextPutAll: '>>#'; nextPutAll: each selector; nextPutAll: lineEnd ].
	(result failures notEmpty or: [ result errors notEmpty ]) ifTrue: [ failed := true ].
	out flush ].
total = 0 ifTrue: [ failed := true. out nextPutAll: 'no test ran'; nextPutAll: lineEnd ].
out nextPutAll: 'Lazy tests: '; nextPutAll: (failed ifTrue: [ 'FAIL' ] ifFalse: [ 'PASS' ]); nextPutAll: lineEnd; flush.
failed ifTrue: [ Smalltalk exitFailure ].
Smalltalk exitSuccess
