"
I check that what a chain opens is closed exactly once: on a normal end, on an error in a block, on a non-local return, on Process>>terminate, on an early stop; by the push path (the terminals) and the pull path (a cursor); for nested (flatCollect:), zipped and concatenated sources; and the errors of a close (ignored while the stack unwinds and on an early stop, signalled after a normal end).
"
Class {
	#name : 'LazyCloseTest',
	#superclass : 'LazyTestCase',
	#category : 'Lazy-Tests',
	#package : 'Lazy-Tests'
}

{ #category : 'helpers' }
LazyCloseTest >> assertReleasedOnce: aSource [

	self assert: aSource opens equals: 1.
	self assert: aSource releases equals: 1.
	self assert: aSource readsAfterClose equals: 0
]

{ #category : 'helpers' }
LazyCloseTest >> firstAbove: anInteger in: aSequence [
	"A non-local return out of the push path"

	aSequence do: [ :x | x > anInteger ifTrue: [ ^ x ] ].
	^ nil
]

{ #category : 'helpers' }
LazyCloseTest >> firstAbove: anInteger inCursor: aCursor [
	"A non-local return out of a cursor's do:"

	aCursor do: [ :x | x > anInteger ifTrue: [ ^ x ] ].
	^ nil
]

{ #category : 'helpers' }
LazyCloseTest >> pipelinesOn: aSource [
	"Sequences over aSource through each stage"

	^ {
		  aSource.
		  aSource collect: [ :x | x ].
		  aSource select: [ :x | true ].
		  aSource reject: [ :x | false ].
		  aSource tap: [ :x | ].
		  aSource drop: 0.
		  aSource dropWhile: [ :x | false ].
		  aSource takeWhile: [ :x | true ].
		  aSource take: 1000.
		  aSource withIndexCollect: [ :x :i | x ].
		  (aSource chunked: 1) collect: [ :chunk | chunk first ].
		  aSource flatCollect: [ :x | Array with: x ].
		  (aSource zip: (1 to: 1000)) collect: [ :pair | pair first ].
		  aSource , #(  ).
		  #(  ) lazy , aSource }
]

{ #category : 'helpers' }
LazyCloseTest >> source [

	^ LazyTestSource on: #( 1 2 3 4 5 )
]

{ #category : 'tests' }
LazyCloseTest >> testCloseErrorAfterNormalEnd [

	| source |
	source := self source closeError: LazyTestCloseError.
	self should: [ (source collect: [ :x | x ]) asArray ] raise: LazyTestCloseError.
	self assertReleasedOnce: source.
	source := self source closeError: LazyTestCloseError.
	self should: [ (source collect: [ :x | x ]) cursor upToEnd ] raise: LazyTestCloseError.
	self assertReleasedOnce: source
]

{ #category : 'tests' }
LazyCloseTest >> testCloseErrorAfterNormalEndUnderTake [
	"take: n over a source of fewer than n elements: the source ends normally, so the error of its close is signalled, by pull as by push, also when the source ends at the n-th pull (5 elements, take: 6); with exactly n elements take: stops early and ignores it"

	#( 6 7 100 ) do: [ :count |
		{ [ :seq | (seq take: count) asArray ]. [ :seq | (seq take: count) cursor upToEnd ] } do: [ :terminal |
			| source |
			source := self source closeError: LazyTestCloseError.
			self should: [ terminal value: (source collect: [ :x | x ]) ] raise: LazyTestCloseError.
			self assertReleasedOnce: source ] ].
	{ [ :seq | (seq take: 5) asArray ]. [ :seq | (seq take: 5) cursor upToEnd ] } do: [ :terminal |
		| source |
		source := self source closeError: LazyTestCloseError.
		self assert: (terminal value: (source collect: [ :x | x ])) equals: #( 1 2 3 4 5 ).
		self assertReleasedOnce: source ]
]

{ #category : 'tests' }
LazyCloseTest >> testCloseErrorIgnoredOnEarlyStop [
	"take:, takeWhile: and zip: (when the other sequence ends first) close their source early, ignoring the errors of that close, by pull as by push"

	{
		[ :seq | (seq take: 2) asArray ].
		[ :seq | (seq take: 2) cursor upToEnd ].
		[ :seq | (seq takeWhile: [ :x | x < 3 ]) asArray ].
		[ :seq | (seq takeWhile: [ :x | x < 3 ]) cursor upToEnd ].
		[ :seq | (seq zip: #( 7 8 ) with: [ :x :y | x ]) asArray ].
		[ :seq | (seq zip: #( 7 8 ) with: [ :x :y | x ]) cursor upToEnd ] } do: [ :terminal |
		| source |
		source := self source closeError: LazyTestCloseError.
		self assert: (terminal value: (source collect: [ :x | x ])) equals: #( 1 2 ).
		self assertReleasedOnce: source ]
]

{ #category : 'tests' }
LazyCloseTest >> testZipCloseErrors [
	"zip: ends when either sequence ends: that one ended normally, the errors of its close are signalled; the other stops early, the errors of its close are ignored, by pull as by push, whichever is the receiver. With two failing closes, the receiver's error is signalled once (its source is closed first)"

	| terminals |
	terminals := {
		             [ :seq | seq asArray ].
		             [ :seq | seq cursor upToEnd ].
		             [ :seq | Array streamContents: [ :out | seq cursor do: [ :each | out nextPut: each ] ] ] }.
	terminals do: [ :terminal |
		| source other seen result |
		"the receiver ends first: the other's close error is ignored"
		other := self source closeError: LazyTestCloseError.
		self assert: (terminal value: (#( 7 8 ) lazy zip: other)) equals: #( #( 7 1 ) #( 8 2 ) ).
		self assertReleasedOnce: other.
		"the other ends first: the receiver's close error is ignored (the mirror)"
		source := self source closeError: LazyTestCloseError.
		self assert: (terminal value: (source zip: #( 7 8 ))) equals: #( #( 1 7 ) #( 2 8 ) ).
		self assertReleasedOnce: source.
		"the one that ended signals"
		other := (LazyTestSource on: #( 1 2 )) closeError: LazyTestCloseError.
		self should: [ terminal value: (#( 7 8 9 ) lazy zip: other) ] raise: LazyTestCloseError.
		self assertReleasedOnce: other.
		source := (LazyTestSource on: #( 1 2 )) closeError: LazyTestCloseError.
		self should: [ terminal value: (source zip: #( 7 8 9 )) ] raise: LazyTestCloseError.
		self assertReleasedOnce: source.
		"both close errors, both of two elements: the receiver ends first; its error is signalled once"
		source := (LazyTestSource on: #( 1 2 )) closeError: LazyTestCloseError.
		other := (LazyTestSource on: #( 3 4 )) closeError: ZeroDivide.
		seen := OrderedCollection new.
		result := [ terminal value: (source zip: other) ]
			          on: Error
			          do: [ :error |
				          seen add: error class.
				          error return: #signalled ].
		self assert: result equals: #signalled.
		self assert: seen asArray equals: { LazyTestCloseError }.
		self assertReleasedOnce: source.
		self assertReleasedOnce: other ]
]

{ #category : 'tests' }
LazyCloseTest >> testCloseErrorIgnoredOnUnwind [

	| source |
	source := self source closeError: LazyTestCloseError.
	self should: [ (source collect: [ :x | x = 3 ifTrue: [ LazyTestError signal ]. x ]) asArray ] raise: LazyTestError.
	self assertReleasedOnce: source.
	source := self source closeError: LazyTestCloseError.
	self should: [ (source collect: [ :x | x = 3 ifTrue: [ LazyTestError signal ]. x ]) cursor upToEnd ] raise: LazyTestError.
	self assertReleasedOnce: source.
	source := self source closeError: LazyTestCloseError.
	self assert: (source detect: [ :x | x = 2 ]) equals: 2.
	self assertReleasedOnce: source.
	source := self source closeError: LazyTestCloseError.
	self assert: (self firstAbove: 1 inCursor: source cursor) equals: 2.
	self assertReleasedOnce: source
]

{ #category : 'tests' }
LazyCloseTest >> testConcatenation [

	| first second third |
	first := LazyTestSource on: #( 1 2 ).
	second := LazyTestSource on: #( 3 4 ).
	third := LazyTestSource on: #( 5 ).
	self assert: (LazySequence concat: { first. second. third }) asArray equals: #( 1 2 3 4 5 ).
	{ first. second. third } do: [ :each | self assertReleasedOnce: each ].
	first := LazyTestSource on: #( 1 2 ).
	second := LazyTestSource on: #( 3 4 ).
	third := LazyTestSource on: #( 5 ).
	self assert: ((LazySequence concat: { first. second. third }) take: 3) cursor upToEnd equals: #( 1 2 3 ).
	self assertReleasedOnce: first; assertReleasedOnce: second.
	self assert: third opens equals: 0
]

{ #category : 'tests' }
LazyCloseTest >> testDroppedCursorIsTheCallers [

	| source cursor |
	source := self source.
	cursor := (source collect: [ :x | x ]) cursor.
	self assert: cursor next equals: 1.
	self assert: source releases equals: 0.
	cursor close.
	cursor close.
	self assertReleasedOnce: source.
	self assert: cursor next isNil.
	self assert: cursor atEnd.
	self assert: cursor isClosed
]

{ #category : 'tests' }
LazyCloseTest >> testEarlyStops [

	| terminals |
	terminals := {
		             [ :seq | seq detect: [ :x | x = 2 ] ].
		             [ :seq | seq detect: [ :x | x = 2 ] ifNone: [ nil ] ].
		             [ :seq | seq anySatisfy: [ :x | x = 2 ] ].
		             [ :seq | seq allSatisfy: [ :x | x < 2 ] ].
		             [ :seq | seq noneSatisfy: [ :x | x = 2 ] ].
		             [ :seq | seq includes: 2 ].
		             [ :seq | seq first ].
		             [ :seq | seq first: 2 ].
		             [ :seq | seq isEmpty ].
		             [ :seq | seq notEmpty ].
		             [ :seq | seq ifEmpty: [ nil ] ].
		             [ :seq | (seq take: 2) asArray ].
		             [ :seq | (seq takeWhile: [ :x | x < 2 ]) asArray ].
		             [ :seq | (seq take: 2) cursor upToEnd ].
		             [ :seq | (seq takeWhile: [ :x | x < 2 ]) cursor upToEnd ] }.
	terminals do: [ :terminal |
		| source |
		source := self source.
		terminal value: source.
		self assertReleasedOnce: source.
		self assert: (source log includes: 'src' -> 5) not ]
]

{ #category : 'tests' }
LazyCloseTest >> testErrorInBlock [

	| source |
	1 to: (self pipelinesOn: self source) size do: [ :index |
		source := self source.
		self should: [ ((self pipelinesOn: source) at: index) do: [ :x | x = 3 ifTrue: [ LazyTestError signal ] ] ] raise: LazyTestError.
		self assertReleasedOnce: source.
		source := self source.
		self should: [ ((self pipelinesOn: source) at: index) cursor do: [ :x | x = 3 ifTrue: [ LazyTestError signal ] ] ] raise: LazyTestError.
		self assertReleasedOnce: source ]
]

{ #category : 'tests' }
LazyCloseTest >> testErrorInNextLeavesTheCursorOpen [

	| source cursor |
	source := self source.
	cursor := (source collect: [ :x | x = 2 ifTrue: [ LazyTestError signal ]. x ]) cursor.
	self assert: cursor next equals: 1.
	self should: [ cursor next ] raise: LazyTestError.
	self assert: source releases equals: 0.
	self assert: cursor next equals: 3.
	cursor close.
	self assertReleasedOnce: source
]

{ #category : 'tests' }
LazyCloseTest >> testFlatCollect [

	| inner outer |
	inner := OrderedCollection new.
	outer := LazyTestSource on: #( 1 2 3 ).
	self assert: (outer flatCollect: [ :x | inner add: (LazyTestSource on: (Array new: x withAll: x)) ]) asArray equals: #( 1 2 2 3 3 3 ).
	self assertReleasedOnce: outer.
	inner do: [ :each | self assertReleasedOnce: each ].
	{ [ :seq | (seq take: 3) asArray ]. [ :seq | (seq take: 3) cursor upToEnd ]. [ :seq | seq detect: [ :x | x = 2 ] ]. [ :seq | (seq cursor next: 3) ] } do: [ :terminal |
		inner := OrderedCollection new.
		outer := LazyTestSource on: #( 1 2 3 ).
		terminal value: (outer flatCollect: [ :x | inner add: (LazyTestSource on: (Array new: x withAll: x)) ]).
		self assert: inner size equals: 2.
		self assert: outer readsAfterClose equals: 0 ].
	{ [ :seq | seq do: [ :x | x = 2 ifTrue: [ LazyTestError signal ] ] ]. [ :seq | seq cursor do: [ :x | x = 2 ifTrue: [ LazyTestError signal ] ] ] } do: [ :terminal |
		inner := OrderedCollection new.
		outer := LazyTestSource on: #( 1 2 3 ).
		self should: [ terminal value: (outer flatCollect: [ :x | inner add: (LazyTestSource on: (Array new: x withAll: x)) ]) ] raise: LazyTestError.
		self assertReleasedOnce: outer.
		self assert: inner size equals: 2.
		inner do: [ :each | self assertReleasedOnce: each ] ]
]

{ #category : 'tests' }
LazyCloseTest >> testFlatCollectEarlyStopClosesInnerAndOuter [

	| inner outer |
	{ [ :seq | (seq take: 3) asArray ]. [ :seq | (seq take: 3) cursor upToEnd ]. [ :seq | seq detect: [ :x | x = 2 ] ] } do: [ :terminal |
		inner := OrderedCollection new.
		outer := LazyTestSource on: #( 1 2 3 ).
		terminal value: (outer flatCollect: [ :x | inner add: (LazyTestSource on: (Array new: x withAll: x)) ]).
		self assertReleasedOnce: outer.
		inner do: [ :each | self assertReleasedOnce: each ] ]
]

{ #category : 'tests' }
LazyCloseTest >> testNonLocalReturn [

	| source |
	1 to: (self pipelinesOn: self source) size do: [ :index |
		source := self source.
		self assert: (self firstAbove: 2 in: ((self pipelinesOn: source) at: index)) equals: 3.
		self assertReleasedOnce: source.
		source := self source.
		self assert: (self firstAbove: 2 inCursor: ((self pipelinesOn: source) at: index) cursor) equals: 3.
		self assertReleasedOnce: source ]
]

{ #category : 'tests' }
LazyCloseTest >> testNormalEnd [

	| source cursor |
	1 to: (self pipelinesOn: self source) size do: [ :index |
		source := self source.
		self assert: ((self pipelinesOn: source) at: index) asArray equals: #( 1 2 3 4 5 ).
		self assertReleasedOnce: source.
		source := self source.
		self assert: ((self pipelinesOn: source) at: index) cursor upToEnd equals: #( 1 2 3 4 5 ).
		self assertReleasedOnce: source.
		source := self source.
		cursor := ((self pipelinesOn: source) at: index) cursor.
		5 timesRepeat: [ cursor next ].
		self assert: source releases equals: 0.
		self assert: cursor next isNil.
		self assertReleasedOnce: source.
		cursor close.
		self assertReleasedOnce: source ]
]

{ #category : 'tests' }
LazyCloseTest >> testTakeClosesBeforeTheLastElement [

	| source seen |
	source := self source.
	seen := OrderedCollection new.
	(source take: 2) do: [ :x | seen add: x -> source releases ].
	self assert: seen asArray equals: { 1 -> 0. 2 -> 1 }.
	source := self source.
	seen := OrderedCollection new.
	(source take: 2) cursor do: [ :x | seen add: x -> source releases ].
	self assert: seen asArray equals: { 1 -> 0. 2 -> 1 }.
	source := self source.
	self assert: (source take: 0) asArray equals: #(  ).
	self assert: (source take: 0) cursor upToEnd equals: #(  ).
	self assert: source opens equals: 0
]

{ #category : 'tests' }
LazyCloseTest >> testTerminate [

	1 to: (self pipelinesOn: self source) size do: [ :index |
		{ [ :seq :block | seq do: block ]. [ :seq :block | seq cursor do: block ] } do: [ :terminal |
			| source semaphore process reached |
			source := self source.
			semaphore := Semaphore new.
			reached := false.
			process := [
			           terminal value: ((self pipelinesOn: source) at: index) value: [ :x |
				           x = 2 ifTrue: [
					           reached := true.
					           semaphore wait ] ] ] forkAt: Processor activePriority + 1.
			self assert: reached.
			self assert: source releases equals: 0.
			process terminate.
			self assertReleasedOnce: source ] ]
]

{ #category : 'tests' }
LazyCloseTest >> testZip [

	| mine theirs |
	mine := LazyTestSource on: #( 1 2 3 ).
	theirs := LazyTestSource on: #( 4 5 ).
	self assert: (mine zip: theirs) asArray equals: #( #( 1 4 ) #( 2 5 ) ).
	self assertReleasedOnce: mine; assertReleasedOnce: theirs.
	mine := LazyTestSource on: #( 1 2 3 ).
	theirs := LazyTestSource on: #( 4 5 ).
	self assert: (mine zip: theirs) cursor upToEnd equals: #( #( 1 4 ) #( 2 5 ) ).
	self assertReleasedOnce: mine; assertReleasedOnce: theirs.
	mine := LazyTestSource on: #(  ).
	theirs := LazyTestSource on: #( 4 5 ).
	self assert: (mine zip: theirs) asArray equals: #(  ).
	self assert: (mine zip: theirs) cursor upToEnd equals: #(  ).
	self assert: theirs opens equals: 0.
	mine := LazyTestSource on: #( 1 2 3 ).
	theirs := LazyTestSource on: #( 4 5 ).
	self should: [ (mine zip: theirs) do: [ :pair | LazyTestError signal ] ] raise: LazyTestError.
	self assertReleasedOnce: mine; assertReleasedOnce: theirs
]

{ #category : 'tests' }
LazyCloseTest >> testZipExplicitCloseSignals [
	"LazyCursor>>close before either sequence of a zip: ended signals the errors of both closes, as it does for any source: the receiver's first; when the receiver's close fails, the other is still closed (quietly)"

	| source other cursor seen |
	other := self source closeError: LazyTestCloseError.
	cursor := (#( 7 8 9 ) lazy zip: other) cursor.
	self assert: cursor next equals: #( 7 1 ).
	self should: [ cursor close ] raise: LazyTestCloseError.
	self assertReleasedOnce: other.
	source := self source closeError: LazyTestCloseError.
	cursor := (source zip: #( 7 8 9 )) cursor.
	self assert: cursor next equals: #( 1 7 ).
	self should: [ cursor close ] raise: LazyTestCloseError.
	self assertReleasedOnce: source.
	"before the first element: the other is not open yet"
	other := self source closeError: LazyTestCloseError.
	cursor := (#( 7 8 9 ) lazy zip: other) cursor.
	cursor close.
	self assert: other opens equals: 0.
	"both fail: the receiver's error, and the other is closed"
	source := self source closeError: LazyTestCloseError.
	other := self source closeError: ZeroDivide.
	cursor := (source zip: other) cursor.
	cursor next.
	seen := OrderedCollection new.
	[ cursor close ]
		on: Error
		do: [ :error |
			seen add: error class.
			error return: nil ].
	self assert: seen asArray equals: { LazyTestCloseError }.
	self assertReleasedOnce: source.
	self assertReleasedOnce: other.
	"an early stop (take:) still ignores the error of the other's close"
	other := self source closeError: LazyTestCloseError.
	self assert: ((#( 7 8 9 ) lazy zip: other) take: 1) cursor upToEnd equals: #( #( 7 1 ) ).
	self assertReleasedOnce: other
]
