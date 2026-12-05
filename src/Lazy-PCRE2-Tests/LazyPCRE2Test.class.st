"
I check Lazy-PCRE2: `lazyMatchesIn:`, `lazyMatchesIn:from:`, `lazyRangesIn:` and `String>>lazyMatchesOf:` answer what `matchesIn:` and `matchingRangesIn:` answer, by push and by pull, in ByteStrings, WideStrings and `PCRE2Utf8`; they are re-iterable and search again at each terminal; `take: 1000` makes 6 calls of the plugin; a PCRE2 error after matches comes after them, by push and by pull; time slices let other processes run and change no answer; a new session in the middle of a cursor goes on; a sequence iterated inside its own iteration opens its own cursor; printing runs nothing. Every test is skipped when the VM has no PCRE2Plugin.
"
Class {
	#name : 'LazyPCRE2Test',
	#superclass : 'TestCase',
	#category : 'Lazy-PCRE2-Tests',
	#package : 'Lazy-PCRE2-Tests'
}

{ #category : 'accessing' }
LazyPCRE2Test class >> defaultTimeLimit [

	^ 60 seconds
]

{ #category : 'helpers' }
LazyPCRE2Test >> calls [
	"The calls of primitiveScan and primitiveSubstitute that the plugin counted so far"

	^ PCRE2 statistics at: #calls
]

{ #category : 'helpers' }
LazyPCRE2Test >> lines: count of: length [
	"count lines of length a, a # and a LF (a catastrophic subject for (\w+\s?)*$)"

	| line |
	line := (String new: length withAll: $a) , '#' , String lf.
	^ String new: count * line size streamContents: [ :stream | count timesRepeat: [ stream nextPutAll: line ] ]
]

{ #category : 'helpers' }
LazyPCRE2Test >> numbers: anInteger [
	"'1 2 3 ... anInteger '"

	^ String new: anInteger * 7 streamContents: [ :stream |
		  1 to: anInteger do: [ :i |
			  stream
				  print: i;
				  space ] ]
]

{ #category : 'helpers' }
LazyPCRE2Test >> offsetsOf: matches [

	^ matches asArray collect: [ :each |
		  {
			  each offsets asArray.
			  each interval } ]
]

{ #category : 'running' }
LazyPCRE2Test >> setUp [

	super setUp.
	PCRE2 isAvailable ifFalse: [ self skip: 'PCRE2Plugin not available' ]
]

{ #category : 'helpers' }
LazyPCRE2Test >> subjects [
	"One text as a ByteString, a WideString and a PCRE2Utf8"

	| text wide |
	text := 'foo 12 bar 345 caf' , (String with: (Character value: 233)) , ' 6 x7y 89' , String lf , 'end 0'.
	wide := WideString new: text size.
	text doWithIndex: [ :each :i | wide at: i put: each ].
	^ {
		  text.
		  wide.
		  (PCRE2Utf8 fromString: text) }
]

{ #category : 'tests' }
LazyPCRE2Test >> testEarlyStopMakesFewCalls [
	"take: 1000 of a million matches: 6 calls of the plugin (16 + 32 + ... + 512 = 1008 matches), and the right ones"

	| regex subject seq before first |
	regex := PCRE2 compile: '\d+'.
	regex matchContext: (PCRE2MatchContext new timeSlice: 0; yourself).
	subject := self numbers: 100000.
	seq := (regex lazyMatchesIn: subject) take: 1000.
	before := self calls.
	first := seq asArray.
	self assert: self calls - before equals: 6.
	self assert: (first collect: [ :each | each string ]) equals: ((1 to: 1000) collect: [ :i | i printString ]).
	before := self calls.
	self assert: (((regex lazyRangesIn: subject) select: [ :each | each size = 2 ]) first: 5) equals: { 19 to: 20. 22 to: 23. 25 to: 26. 28 to: 29. 31 to: 32 }.
	self assert: self calls - before equals: 1.
	"detect: and first stop at once: the 17th match is in the second call"
	before := self calls.
	self assert: ((regex lazyMatchesIn: subject) detect: [ :each | each string = '17' ]) start equals: 40.
	self assert: (regex lazyMatchesIn: subject) first string equals: '1'.
	self assert: self calls - before equals: 3
]

{ #category : 'tests' }
LazyPCRE2Test >> testFailureAfterMatches [
	"The match limit is exceeded after 100 matches: they come first, then the error, by push and by pull"

	| regex subject count error cursor |
	regex := PCRE2 compile: '\d|(a+)+$'.
	regex matchContext: PCRE2MatchContext strict.
	subject := (String new: 200 streamContents: [ :stream | 100 timesRepeat: [ stream nextPutAll: '1 ' ] ]) , (String new: 40 withAll: $a) , '!'.
	count := 0.
	error := [
	         (regex lazyMatchesIn: subject) do: [ :each | count := count + 1 ].
	         nil ]
		         on: PCRE2LimitExceeded
		         do: [ :e | e return: e ].
	self assert: count equals: 100.
	self assert: error class identicalTo: PCRE2LimitExceeded.
	count := 0.
	cursor := (regex lazyRangesIn: subject) cursor.
	error := [
	         [ cursor next notNil ] whileTrue: [ count := count + 1 ].
	         nil ]
		         on: PCRE2LimitExceeded
		         do: [ :e | e return: e ].
	self assert: count equals: 100.
	self assert: error class identicalTo: PCRE2LimitExceeded.
	cursor close.
	"a stage after the source sees the 100 first"
	self assert: ((regex lazyMatchesIn: subject) take: 100) count equals: 100
]

{ #category : 'tests' }
LazyPCRE2Test >> testFrom [

	| regex |
	regex := PCRE2 compile: '\w+'.
	self assert: ((regex lazyMatchesIn: 'abc def ghi' from: 6) collect: [ :each | each string ]) asArray equals: #( 'ef' 'ghi' ).
	self assert: (regex lazyMatchesIn: 'abc def ghi' from: 12) isEmpty.
	self should: [ (regex lazyMatchesIn: 'abc' from: 9) asArray ] raise: PCRE2ArgumentError
]

{ #category : 'tests' }
LazyPCRE2Test >> testMatchesAsEager [
	"The matches and ranges of every kind of subject, by push (asArray, do:) and by pull (cursor), as matchesIn: and matchingRangesIn: answer them"

	#( '\d+' '\w+' 'x*' '(?<n>\d)(\d)?' '\p{Ll}+' '(?m)^\w+' ) do: [ :pattern |
		| regex |
		regex := PCRE2 compile: pattern.
		self subjects do: [ :subject |
			| expected seq |
			expected := self offsetsOf: (regex matchesIn: subject).
			seq := regex lazyMatchesIn: subject.
			self assert: (self offsetsOf: seq asArray) equals: expected.
			self assert: (self offsetsOf: seq cursor upToEnd) equals: expected.
			self assert: (self offsetsOf: (Array streamContents: [ :stream | seq do: [ :each | stream nextPut: each ] ])) equals: expected.
			self assert: (regex lazyRangesIn: subject) asArray equals: (regex matchingRangesIn: subject).
			self assert: (regex lazyRangesIn: subject) cursor upToEnd equals: (regex matchingRangesIn: subject) ] ]
]

{ #category : 'tests' }
LazyPCRE2Test >> testNestedIteration [
	"A sequence iterated inside its own iteration opens a cursor of its own"

	| seq pairs |
	seq := (PCRE2 compile: '\d') lazyRangesIn: 'a1b2c3'.
	pairs := OrderedCollection new.
	seq do: [ :outer | seq do: [ :inner | pairs add: outer first -> inner first ] ].
	self assert: pairs size equals: 9.
	self assert: pairs first equals: 2 -> 2.
	self assert: pairs last equals: 6 -> 6
]

{ #category : 'tests' }
LazyPCRE2Test >> testNewSessionInTheMiddle [
	"After a new session (an image restart) a cursor that was open compiles the pattern again and goes on; the recipe iterates again"

	| regex seq cursor starts |
	regex := PCRE2 compile: 'a'.
	seq := regex lazyMatchesIn: (String new: 5000 withAll: $a).
	cursor := seq cursor.
	starts := OrderedCollection new.
	100 timesRepeat: [ starts add: cursor next start ].
	[
	PCRE2Primitives testHook: #session value: Object new.
	cursor do: [ :each | starts add: each start ].
	self assert: starts asArray equals: (1 to: 5000) asArray.
	self assert: seq count equals: 5000 ] ensure: [ PCRE2Primitives clearTestHooks ]
]

{ #category : 'tests' }
LazyPCRE2Test >> testPrintingRunsNothing [

	| regex seq before |
	regex := PCRE2 compile: '\d+'.
	before := self calls.
	seq := (regex lazyMatchesIn: 'a1b22' from: 2) collect: [ :each | each string ].
	self assert: (seq printString includesSubstring: ' lazyMatchesIn: ''a1b22'' from: 2').
	self assert: ((regex lazyRangesIn: 'a1') printString includesSubstring: ' lazyRangesIn: ''a1''').
	self assert: self calls equals: before.
	self assert: seq asArray equals: #( '1' '22' ).
	self assert: self calls equals: before + 1
]

{ #category : 'tests' }
LazyPCRE2Test >> testReiterable [
	"Each terminal searches again, in the subject as it is then"

	| subject seq |
	subject := 'a1b2' copy.
	seq := (PCRE2 compile: '\d') lazyRangesIn: subject.
	self assert: seq asArray equals: { 2 to: 2. 4 to: 4 }.
	self assert: seq count equals: 2.
	subject at: 1 put: $9.
	self assert: seq asArray equals: { 1 to: 1. 2 to: 2. 4 to: 4 }
]

{ #category : 'tests' }
LazyPCRE2Test >> testStringConvenience [

	| regex |
	self assert: (('a1b22' lazyMatchesOf: '\d+') collect: [ :each | each string ]) asArray equals: #( '1' '22' ).
	self assert: ('a1b22' lazyMatchesOf: '\d+') count equals: 2.
	regex := PCRE2 compile: '[a-z]'.
	self assert: (('a1b22' lazyMatchesOf: regex) collect: [ :each | each interval ]) asArray equals: { 1 to: 1. 3 to: 3 }.
	self assert: (#symbol lazyMatchesOf: 'o') count equals: 1.
	"a pattern that does not compile: at once"
	self should: [ 'abc' lazyMatchesOf: '(' ] raise: PCRE2CompileError
]

{ #category : 'tests' }
LazyPCRE2Test >> testTimeSlices [
	"With slices of 1 ms the catastrophic search takes many calls: another process runs between them, and the answers are those of the search without slices"

	| regex subject expected counter process answer |
	regex := PCRE2 compile: '(?m)(\w+\s?)*$'.
	subject := self lines: 60 of: 14.
	regex matchContext: (PCRE2MatchContext new timeSlice: 0; yourself).
	expected := regex matchingRangesIn: subject.
	regex matchContext: (PCRE2MatchContext new timeSlice: 1; yourself).
	counter := 0.
	process := [
	           [
	           counter := counter + 1.
	           Processor yield ] repeat ] forkAt: Processor activePriority.
	[ answer := ((regex lazyRangesIn: subject) collect: [ :each | each ]) asArray ] ensure: [ process terminate ].
	self assert: answer equals: expected.
	self assert: expected size equals: 61.
	self assert: counter > 0
]
