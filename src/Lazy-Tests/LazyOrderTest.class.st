"
I check the order of the side effects: each stage evaluates its block once per element that reaches it, element by element, when the element is computed; the pull path and the push path log the same events in the same order (the source's open, reads, end and close included).
"
Class {
	#name : 'LazyOrderTest',
	#superclass : 'LazyTestCase',
	#category : 'Lazy-Tests',
	#package : 'Lazy-Tests'
}

{ #category : 'helpers' }
LazyOrderTest >> logsOf: aPipelineBlock [
	"The logs of the push path (do:) and of the pull path (cursor do:) of the sequence that aPipelineBlock makes from a log"

	^ { [ :seq :log | seq do: [ :x | log add: #out -> x ] ]. [ :seq :log | seq cursor do: [ :x | log add: #out -> x ] ] } collect: [ :terminal |
		  | log |
		  log := OrderedCollection new.
		  terminal value: (aPipelineBlock value: log) value: log.
		  log asArray ]
]

{ #category : 'helpers' }
LazyOrderTest >> source: anArray log: aLog [

	^ LazyTestSource named: 'src' on: anArray log: aLog
]

{ #category : 'tests' }
LazyOrderTest >> testElementByElement [

	| logs |
	logs := self logsOf: [ :log |
		        ((((self source: #( 1 2 3 4 5 ) log: log) tap: [ :x | log add: #tap -> x ]) select: [ :x |
			          log add: #sel -> x.
			          x odd ]) collect: [ :x |
			         log add: #col -> x.
			         x * 10 ]) take: 2 ].
	self assert: logs first equals: {
			('src' -> #open).
			('src' -> 1). (#tap -> 1). (#sel -> 1). (#col -> 1). (#out -> 10).
			('src' -> 2). (#tap -> 2). (#sel -> 2).
			('src' -> 3). (#tap -> 3). (#sel -> 3). (#col -> 3).
			('src' -> #close).
			(#out -> 30) }.
	self assert: logs second equals: logs first
]

{ #category : 'tests' }
LazyOrderTest >> testEagerIsStageByStage [
	"The difference that lazy makes, for the record"

	| log |
	log := OrderedCollection new.
	((#( 1 2 ) collect: [ :x | log add: #col -> x. x ]) select: [ :x | log add: #sel -> x. true ]).
	self assert: log asArray equals: { #col -> 1. #col -> 2. #sel -> 1. #sel -> 2 }.
	log := OrderedCollection new.
	((#( 1 2 ) lazy collect: [ :x | log add: #col -> x. x ]) select: [ :x | log add: #sel -> x. true ]) asArray.
	self assert: log asArray equals: { #col -> 1. #sel -> 1. #col -> 2. #sel -> 2 }
]

{ #category : 'tests' }
LazyOrderTest >> testEveryStageLogsTheSameInBothPaths [

	| stages |
	stages := {
		          [ :seq :log | seq collect: [ :x | log add: #col -> x. x ] ].
		          [ :seq :log | seq select: [ :x | log add: #sel -> x. x odd ] ].
		          [ :seq :log | seq reject: [ :x | log add: #rej -> x. x odd ] ].
		          [ :seq :log | seq take: 2 ].
		          [ :seq :log | seq take: 0 ].
		          [ :seq :log | seq take: 9 ].
		          [ :seq :log | seq drop: 2 ].
		          [ :seq :log | seq takeWhile: [ :x | log add: #tw -> x. x < 3 ] ].
		          [ :seq :log | seq dropWhile: [ :x | log add: #dw -> x. x < 3 ] ].
		          [ :seq :log | seq withIndexCollect: [ :x :i | log add: i -> x. x ] ].
		          [ :seq :log | seq tap: [ :x | log add: #tap -> x ] ].
		          [ :seq :log | seq chunked: 2 ].
		          [ :seq :log | seq chunked: 5 ].
		          [ :seq :log | seq flatCollect: [ :x | LazyTestSource named: 'inner' , x printString on: (Array new: x \\ 3 withAll: x) log: log ] ].
		          [ :seq :log | seq zip: (LazyTestSource named: 'other' on: #( 7 8 9 ) log: log) ].
		          [ :seq :log | seq zip: (LazyTestSource named: 'other' on: #( 7 8 9 10 11 12 ) log: log) with: [ :a :b | log add: #zip -> a. a + b ] ].
		          [ :seq :log | seq , (LazyTestSource named: 'tail' on: #( 6 7 ) log: log) ].
		          [ :seq :log | (LazyTestSource named: 'head' on: #( 6 7 ) log: log) , seq ] }.
	stages do: [ :stage |
		| logs |
		logs := self logsOf: [ :log | stage value: (self source: #( 1 2 3 4 5 ) log: log) value: log ].
		self assert: logs second equals: logs first.
		logs := self logsOf: [ :log | ((stage value: (self source: #( 1 2 3 4 5 ) log: log) value: log) collect: [ :x | log add: #after -> x. x ]) take: 2 ].
		self assert: logs second equals: logs first ]
]

{ #category : 'tests' }
LazyOrderTest >> testNothingRunsBeforeATerminal [

	| log sequence |
	log := OrderedCollection new.
	sequence := ((self source: #( 1 2 3 ) log: log) collect: [ :x | log add: #col -> x. x ]) select: [ :x | log add: #sel -> x. true ].
	sequence printString.
	self assert: log isEmpty.
	sequence cursor.
	self assert: log asArray equals: { 'src' -> #open }
]

{ #category : 'tests' }
LazyOrderTest >> testPeekComputesAhead [

	| log cursor |
	log := OrderedCollection new.
	cursor := (#( 1 2 3 ) lazy collect: [ :x | log add: x. x ]) cursor.
	self assert: cursor next equals: 1.
	self assert: log asArray equals: #( 1 ).
	self deny: cursor atEnd.
	self assert: log asArray equals: #( 1 2 ).
	self assert: cursor peek equals: 2.
	self assert: cursor next equals: 2.
	self assert: log asArray equals: #( 1 2 ).
	self assert: (cursor nextIfEnd: [ nil ]) equals: 3.
	self assert: log asArray equals: #( 1 2 3 )
]
