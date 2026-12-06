"
I check the native sources (`opening:` over a batch source, `openingCursor:` over a next/close object) with LazyFakeBatchSource: a failure of the source is signalled at exactly the failed element, for every batch size; `skipFailed:` skips it when the source can, and only it; the source is closed once on every exit (end, error, failure, early stop, non-local return, terminate, a stale session), also inside `flatCollect:`; the errors of close (E3); `LazyGrowth`.
"
Class {
	#name : 'LazyBatchTest',
	#superclass : 'LazyTestCase',
	#category : 'Lazy-Tests',
	#package : 'Lazy-Tests'
}

{ #category : 'helpers' }
LazyBatchTest >> collectFrom: aBlock [
	"{ the elements that aBlock pushes into the block it is given. the LazyFakeFailure that ended it, or nil }"

	| elements failure |
	elements := OrderedCollection new.
	failure := [
	           aBlock value: [ :each | elements add: each ].
	           nil ]
		           on: LazyFakeFailure
		           do: [ :error | error return: error ].
	^ {
		  elements asArray.
		  failure }
]

{ #category : 'helpers' }
LazyBatchTest >> firstAbove: anInteger in: aSequence [

	aSequence do: [ :x | x > anInteger ifTrue: [ ^ x ] ].
	^ nil
]

{ #category : 'helpers' }
LazyBatchTest >> firstAbove: anInteger inCursor: aCursor [

	aCursor do: [ :x | x > anInteger ifTrue: [ ^ x ] ].
	^ nil
]

{ #category : 'helpers' }
LazyBatchTest >> makers [
	"The two kinds of native source over a spec"

	^ {
		  [ :spec | spec sequence ].
		  [ :spec | spec cursorSequence ] }
]

{ #category : 'helpers' }
LazyBatchTest >> spec [

	^ LazyFakeBatchSpec on: #( 1 2 3 4 5 6 ) batchSize: 2
]

{ #category : 'tests' }
LazyBatchTest >> testCloseErrors [
	"E3: an error of the source's close is signalled after a normal end and by LazyCursor>>close, and ignored on an error, a failure, an early stop and a non-local return, by pull as by push"

	| spec cursor |
	self makers do: [ :make |
		{
			[ :seq | seq asArray ].
			[ :seq | seq cursor upToEnd ].
			[ :seq | seq do: [ :x | ] ].
			[ :seq | seq count ] } do: [ :terminal |
			spec := self spec closeError: LazyTestCloseError; yourself.
			self should: [ terminal value: (make value: spec) ] raise: LazyTestCloseError.
			self assert: spec isReleased ].
		{
			[ :seq | (seq take: 2) asArray ].
			[ :seq | (seq take: 2) cursor upToEnd ].
			[ :seq | (seq takeWhile: [ :x | x < 3 ]) asArray ].
			[ :seq | (seq takeWhile: [ :x | x < 3 ]) cursor upToEnd ].
			[ :seq | ((seq zip: #( 7 8 )) collect: [ :pair | pair first ]) asArray ].
			[ :seq | ((seq zip: #( 7 8 )) collect: [ :pair | pair first ]) cursor upToEnd ].
			[ :seq | seq first: 2 ] } do: [ :terminal |
			spec := self spec closeError: LazyTestCloseError; yourself.
			self assert: (terminal value: (make value: spec)) equals: #( 1 2 ).
			self assert: spec isReleased ].
		spec := self spec closeError: LazyTestCloseError; yourself.
		self assert: ((make value: spec) detect: [ :x | x = 2 ]) equals: 2.
		self assert: spec isReleased.
		spec := self spec closeError: LazyTestCloseError; yourself.
		self assert: (self firstAbove: 2 in: (make value: spec)) equals: 3.
		self assert: spec isReleased.
		spec := self spec closeError: LazyTestCloseError; yourself.
		self assert: (self firstAbove: 2 inCursor: (make value: spec) cursor) equals: 3.
		self assert: spec isReleased.
		spec := self spec closeError: LazyTestCloseError; yourself.
		self should: [ (make value: spec) do: [ :x | x = 3 ifTrue: [ LazyTestError signal ] ] ] raise: LazyTestError.
		self assert: spec isReleased.
		spec := self spec closeError: LazyTestCloseError; failAt: 4; yourself.
		self should: [ (make value: spec) asArray ] raise: LazyFakeFailure.
		self assert: spec isReleased.
		spec := self spec closeError: LazyTestCloseError; failAt: 4; yourself.
		self should: [ (make value: spec) cursor upToEnd ] raise: LazyFakeFailure.
		self assert: spec isReleased.
		spec := self spec closeError: LazyTestCloseError; yourself.
		cursor := (make value: spec) cursor.
		self assert: cursor next equals: 1.
		self should: [ cursor close ] raise: LazyTestCloseError.
		self assert: spec isReleased ]
]

{ #category : 'tests' }
LazyBatchTest >> testCloseOnceOnEveryExit [

	| spec |
	self makers do: [ :make |
		{
			[ :seq | seq asArray ].
			[ :seq | seq cursor upToEnd ].
			[ :seq | seq do: [ :x | ] ].
			[ :seq | (seq take: 3) asArray ].
			[ :seq | (seq take: 3) cursor upToEnd ].
			[ :seq | seq detect: [ :x | x = 3 ] ].
			[ :seq | seq first ].
			[ :seq | seq isEmpty ].
			[ :seq | seq anySatisfy: [ :x | x = 5 ] ].
			[ :seq | (seq takeWhile: [ :x | x < 4 ]) cursor upToEnd ].
			[ :seq | self firstAbove: 2 in: seq ].
			[ :seq | self firstAbove: 2 inCursor: seq cursor ].
			[ :seq | seq cursor next; close ].
			[ :seq | seq cursor atEnd; close ] } do: [ :terminal |
			spec := self spec.
			terminal value: (make value: spec).
			self assert: spec isReleased.
			self assert: spec opens equals: 1 ].
		{
			[ :seq | seq do: [ :x | x = 3 ifTrue: [ LazyTestError signal ] ] ].
			[ :seq | seq cursor do: [ :x | x = 3 ifTrue: [ LazyTestError signal ] ] ].
			[ :seq | (seq collect: [ :x | x = 3 ifTrue: [ LazyTestError signal ]. x ]) asArray ] } do: [ :terminal |
			spec := self spec.
			self should: [ terminal value: (make value: spec) ] raise: LazyTestError.
			self assert: spec isReleased ].
		{ [ :seq | seq asArray ]. [ :seq | seq cursor upToEnd ]. [ :seq | (seq select: [ :x | true ]) count ] } do: [ :terminal |
			spec := self spec failAt: 4; yourself.
			self should: [ terminal value: (make value: spec) ] raise: LazyFakeFailure.
			self assert: spec isReleased ].
		{ [ :seq :block | seq do: block ]. [ :seq :block | seq cursor do: block ]. [ :seq :block | (seq collect: [ :x | x ]) do: block ] } do: [ :terminal |
			| semaphore process reached |
			spec := self spec.
			semaphore := Semaphore new.
			reached := false.
			process := [
			           terminal value: (make value: spec) value: [ :x |
				           x = 3 ifTrue: [
					           reached := true.
					           semaphore wait ] ] ] forkAt: Processor activePriority + 1.
			self assert: reached.
			self assert: spec closes equals: 0.
			process terminate.
			self assert: spec isReleased ] ]
]

{ #category : 'tests' }
LazyBatchTest >> testFailureAtExactlyTheElement [
	"A failure at element k is signalled after the k - 1 elements before it, at the pull that reaches k, for every batch size from 1 to k + 1"

	#( 1 2 3 5 8 ) do: [ :k |
		| expected |
		expected := (1 to: k - 1) asArray.
		1 to: k + 1 do: [ :size |
			self makers do: [ :make |
				{
					[ :seq :block | seq do: block ].
					[ :seq :block | seq cursor do: block ].
					[ :seq :block | (seq collect: [ :x | x ]) do: block ].
					[ :seq :block | ((seq select: [ :x | true ]) collect: [ :x | x ]) cursor do: block ] } do: [ :terminal |
					| spec result |
					spec := (LazyFakeBatchSpec on: (1 to: 12) asArray batchSize: size) failAt: k; yourself.
					result := self collectFrom: [ :block | terminal value: (make value: spec) value: block ].
					self assert: result first equals: expected.
					self assert: result second index equals: k.
					self assert: spec isReleased ].
				(LazyFakeBatchSpec on: (1 to: 12) asArray batchSize: size) failAt: k; yourself; in: [ :spec |
					| cursor |
					cursor := (make value: spec) cursor.
					expected do: [ :x | self assert: cursor next equals: x ].
					self should: [ cursor next ] raise: LazyFakeFailure.
					self assert: spec closes equals: 0.
					cursor close.
					self assert: spec isReleased ] ] ] ]
]

{ #category : 'tests' }
LazyBatchTest >> testGrowth [

	| growth spec |
	growth := LazyGrowth first: 16 cap: 256.
	self assert: ((1 to: 7) collect: [ :i | growth next ]) asArray equals: #( 16 32 64 128 256 256 256 ).
	growth reset.
	self assert: growth peek equals: 16.
	self assert: growth next equals: 16.
	self assert: LazyGrowth new first equals: 16.
	self assert: LazyGrowth new cap equals: 256.
	growth := LazyGrowth first: 5 cap: 12.
	self assert: ((1 to: 4) collect: [ :i | growth next ]) asArray equals: #( 5 10 12 12 ).
	growth := LazyGrowth first: 1 cap: 1.
	self assert: ((1 to: 2) collect: [ :i | growth next ]) asArray equals: #( 1 1 ).
	self should: [ LazyGrowth first: 0 cap: 8 ] raise: LazyError.
	self should: [ LazyGrowth first: 9 cap: 8 ] raise: LazyError.
	self should: [ LazyGrowth first: 1.5 cap: 8 ] raise: LazyError.
	spec := (LazyFakeBatchSpec on: (1 to: 1000) asArray) growth: (LazyGrowth first: 16 cap: 256); yourself.
	self assert: spec sequence asArray equals: (1 to: 1000) asArray.
	self assert: spec batchSizes asArray equals: #( 16 32 64 128 256 256 248 ).
	spec := (LazyFakeBatchSpec on: (1 to: 1000) asArray) growth: (LazyGrowth first: 16 cap: 256); yourself.
	self assert: (spec sequence take: 10) asArray equals: (1 to: 10) asArray.
	self assert: spec batchSizes asArray equals: #( 16 ).
	self assert: spec isReleased
]

{ #category : 'tests' }
LazyBatchTest >> testNestedFlatCollect [
	"Every source that a flatCollect: opens is closed once, on every exit"

	{
		[ :seq | self assert: seq asArray equals: #( 1 2 2 3 3 3 ) ].
		[ :seq | self assert: seq cursor upToEnd equals: #( 1 2 2 3 3 3 ) ].
		[ :seq | self assert: (seq take: 3) asArray equals: #( 1 2 2 ) ].
		[ :seq | self assert: (seq take: 3) cursor upToEnd equals: #( 1 2 2 ) ].
		[ :seq | self assert: (seq detect: [ :x | x = 2 ]) equals: 2 ].
		[ :seq | self assert: (self firstAbove: 1 in: seq) equals: 2 ].
		[ :seq | self assert: (self firstAbove: 1 inCursor: seq cursor) equals: 2 ].
		[ :seq | seq cursor next: 3; close ].
		[ :seq | self should: [ seq do: [ :x | x = 3 ifTrue: [ LazyTestError signal ] ] ] raise: LazyTestError ].
		[ :seq | self should: [ seq cursor do: [ :x | x = 3 ifTrue: [ LazyTestError signal ] ] ] raise: LazyTestError ] } do: [ :terminal |
		self makers do: [ :make |
			| outer inners |
			outer := LazyFakeBatchSpec on: #( 1 2 3 ) batchSize: 2.
			inners := OrderedCollection new.
			terminal value: ((make value: outer) flatCollect: [ :x | make value: (inners add: (LazyFakeBatchSpec on: (Array new: x withAll: x) batchSize: 2)) ]).
			self assert: outer isReleased.
			self deny: inners isEmpty.
			inners do: [ :each | self assert: each isReleased ] ] ].
	self makers do: [ :make |
		{ [ :seq | seq asArray ]. [ :seq | seq cursor upToEnd ] } do: [ :terminal |
			| outer inners |
			outer := LazyFakeBatchSpec on: #( 1 2 3 ) batchSize: 2.
			inners := OrderedCollection new.
			self should: [
				terminal value: ((make value: outer) flatCollect: [ :x |
						 | inner |
						 inner := LazyFakeBatchSpec on: (Array new: x withAll: x) batchSize: 2.
						 x = 3 ifTrue: [ inner failAt: 2 ].
						 make value: (inners add: inner) ]) ]
				raise: LazyFakeFailure.
			self assert: outer isReleased.
			self assert: inners size equals: 3.
			inners do: [ :each | self assert: each isReleased ] ] ]
]

{ #category : 'tests' }
LazyBatchTest >> testOpeningIsReiterable [

	| spec seq |
	self makers do: [ :make |
		spec := self spec.
		seq := make value: spec.
		self assert: (seq printString includesSubstring: 'opening').
		self assert: ((seq skipFailed: LazyFakeFailure do: [ :e | ]) printString includesSubstring: 'skipFailed: LazyFakeFailure').
		self assert: spec opens equals: 0.
		self assert: seq asArray equals: #( 1 2 3 4 5 6 ).
		self assert: (seq collect: [ :x | x * 2 ]) asArray equals: #( 2 4 6 8 10 12 ).
		self assert: seq count equals: 6.
		self assert: seq cursor upToEnd equals: #( 1 2 3 4 5 6 ).
		self assert: spec opens equals: 4.
		self assert: spec isReleased ]
]

{ #category : 'tests' }
LazyBatchTest >> testOnceOnlySources [
	"fromBatchSource: and fromCursor: read a source that exists from where it is, once: the first terminal closes it (also on an early stop), and a second one signals LazyAlreadyConsumed, which names the first"

	{
		{
			[ :source | LazySequence fromBatchSource: source ].
			[ :source | source nextBatch ].
			#( 3 4 ) }.
		{
			[ :source | LazySequence fromCursor: source ].
			[ :source | source next ].
			#( 2 3 ) } } do: [ :case |
		| wrap spec source seq consumer |
		wrap := case first.
		spec := self spec.
		source := spec open.
		case second value: source.
		seq := wrap value: source.
		self assert: (seq printString endsWith: ' lazy)').
		self assert: spec opens equals: 1.
		self assert: (seq take: 2) asArray equals: case third.
		self assert: source isClosed.
		self assert: spec isReleased.
		consumer := [
		            seq count.
		            nil ]
			            on: LazyAlreadyConsumed
			            do: [ :error | error return: error consumer ].
		self assert: consumer equals: #asArray.
		self should: [ seq cursor ] raise: LazyAlreadyConsumed.
		self assert: spec closes equals: 1.
		spec := self spec.
		seq := wrap value: spec open.
		self assert: seq asArray equals: #( 1 2 3 4 5 6 ).
		self assert: spec isReleased.
		self should: [ seq asArray ] raise: LazyAlreadyConsumed ]
]

{ #category : 'tests' }
LazyBatchTest >> testSkipContinues [

	self makers do: [ :make |
		1 to: 8 do: [ :size |
			| spec errors expected |
			spec := (LazyFakeBatchSpec on: (1 to: 12) asArray batchSize: size)
				        failAt: 3;
				        failAt: 4;
				        failAt: 7;
				        failAt: 12;
				        yourself.
			expected := #( 1 2 5 6 8 9 10 11 ).
			errors := OrderedCollection new.
			self assert: ((make value: spec) skipFailed: LazyFakeFailure do: [ :error | errors add: error index ]) asArray equals: expected.
			self assert: errors asArray equals: #( 3 4 7 12 ).
			self assert: spec skips equals: 4.
			self assert: ((make value: spec) skipFailed: LazyFakeFailure) cursor upToEnd equals: expected.
			self assert: ((((make value: spec) collect: [ :x | x * 10 ]) select: [ :x | true ]) skipFailed: ZeroDivide , LazyFakeFailure) asArray equals: expected * 10.
			self assert: ((((make value: spec) skipFailed: LazyFakeFailure) collect: [ :x | x * 10 ]) take: 3) asArray equals: #( 10 20 50 ).
			self assert: (((make value: spec) skipFailed: LazyFakeFailure) detect: [ :x | x > 6 ]) equals: 8.
			self assert: spec isReleased ] ]
]

{ #category : 'tests' }
LazyBatchTest >> testSkipFailedTakesErrorsOnly [
	"skipFailed: takes an Error class or an ExceptionSet of them (with exclusions or not): a Warning or another Exception that is no Error could never be skipped (the sources catch Errors), so it is refused when the sequence is made; so is an ExceptionSet that names no class, or excludes every class it names, which skips nothing, and one that excludes what is no exception"

	| seq |
	seq := (1 to: 3) lazy.
	{ Warning. Notification. Exception. ZeroDivide , Warning. Error , (Warning , ZeroDivide). 'Error'. nil. Object. ExceptionSet new. ExceptionSet new , ExceptionSet new. Error - Error. ZeroDivide - ZeroDivide. Error - Exception. ZeroDivide - Error. Error - (ZeroDivide , Error). Error - ZeroDivide - Error. ExceptionSet new - ZeroDivide. Error - 42. Error - 'Error'. Error - nil. Error - (ZeroDivide , 42) } do: [ :each |
		self should: [ seq skipFailed: each ] raise: LazyError.
		self should: [ seq skipFailed: each do: [ :e | ] ] raise: LazyError ].
	{ Error. LazyFakeFailure. ZeroDivide , LazyFakeFailure. Error - ZeroDivide. ZeroDivide , (LazyFakeFailure , Error). ZeroDivide , ExceptionSet new. Error - Warning. ZeroDivide , (Error - ZeroDivide). Error - (ZeroDivide - ZeroDivide). (Error - ZeroDivide) , ZeroDivide } do: [ :each |
		self assert: (seq skipFailed: each) asArray equals: #( 1 2 3 ) ]
]

{ #category : 'tests' }
LazyBatchTest >> testSkipOnlySourceFailures [
	"skipFailed: skips the failures of the sources of its chain that can skip them, and only the exceptions it names"

	| spec inner result |
	self makers do: [ :make |
		spec := (LazyFakeBatchSpec on: (1 to: 6) asArray batchSize: 2) failAt: 3; canSkip: false; yourself.
		result := self collectFrom: [ :block | ((make value: spec) skipFailed: LazyFakeFailure) do: block ].
		self assert: result first equals: #( 1 2 ).
		self assert: result second index equals: 3.
		self assert: spec isReleased.
		spec := (LazyFakeBatchSpec on: (1 to: 6) asArray batchSize: 2) failAt: 3; yourself.
		result := self collectFrom: [ :block | ((make value: spec) skipFailed: ZeroDivide) do: block ].
		self assert: result first equals: #( 1 2 ).
		self assert: result second index equals: 3.
		self assert: spec isReleased.
		spec := self spec.
		self should: [ (((make value: spec) collect: [ :x | x = 2 ifTrue: [ LazyFakeFailure new index: 0; signal ]. x ]) skipFailed: LazyFakeFailure) asArray ] raise: LazyFakeFailure.
		self assert: spec isReleased.
		spec := self spec.
		inner := (LazyFakeBatchSpec on: #( 1 2 3 ) batchSize: 2) failAt: 2; yourself.
		self should: [ (((make value: spec) collect: [ :x | (make value: inner) asArray ]) skipFailed: LazyFakeFailure) asArray ] raise: LazyFakeFailure.
		self assert: spec isReleased.
		self assert: inner isReleased.
		self assert: inner skips equals: 0.
		spec := LazyFakeBatchSpec on: #( 1 2 3 ) batchSize: 2.
		inner := (LazyFakeBatchSpec on: #( 1 2 3 ) batchSize: 2) failAt: 2; yourself.
		self assert: (((make value: spec) flatCollect: [ :x | make value: inner ]) skipFailed: LazyFakeFailure) asArray equals: #( 1 3 1 3 1 3 ).
		self assert: inner skips equals: 3.
		self assert: spec isReleased.
		self assert: inner isReleased ].
	self assert: (#( 1 2 3 ) lazy skipFailed: Error) asArray equals: #( 1 2 3 ).
	self should: [ #( 1 2 3 ) lazy skipFailed: 3 ] raise: LazyError
]

{ #category : 'tests' }
LazyBatchTest >> testStaleSession [
	"A source opened in a session that ended fails at its next batch, after the elements of the batch it already answered; the recipe opens a new source"

	| spec seq cursor |
	spec := LazyFakeBatchSpec on: (1 to: 10) asArray batchSize: 4.
	seq := spec sequence collect: [ :x | x ].
	cursor := seq cursor.
	self assert: (cursor next: 2) equals: #( 1 2 ).
	spec restart.
	self assert: (cursor next: 2) equals: #( 3 4 ).
	self should: [ cursor next ] raise: LazyFakeStale.
	cursor close.
	self assert: spec isReleased.
	self assert: seq asArray equals: (1 to: 10) asArray.
	self assert: spec opens equals: 2.
	self assert: spec isReleased.
	self should: [ seq do: [ :x | x = 2 ifTrue: [ spec restart ] ] ] raise: LazyFakeStale.
	self assert: spec opens equals: 3.
	self assert: spec isReleased.
	self assert: (seq skipFailed: LazyFakeFailure) cursor upToEnd equals: (1 to: 10) asArray.
	self assert: spec isReleased
]
