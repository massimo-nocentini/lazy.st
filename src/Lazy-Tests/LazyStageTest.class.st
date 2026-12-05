"
I check every stage: its pull path, its push path and Pharo's eager collections answer the same elements, on 0, 1, 2 and 1000 elements and on nil elements, from every kind of source; and the misuses that signal LazyError.
"
Class {
	#name : 'LazyStageTest',
	#superclass : 'LazyTestCase',
	#category : 'Lazy-Tests',
	#package : 'Lazy-Tests'
}

{ #category : 'tests' }
LazyStageTest >> testChained [

	self
		assertStage: [ :seq | ((((seq select: [ :x | x notNil ]) collect: [ :x | x * 3 ]) reject: [ :x | x even ]) drop: 1) take: 100 ]
		eager: [ :input |
			| result |
			result := ((input select: [ :x | x notNil ]) collect: [ :x | x * 3 ]) reject: [ :x | x even ].
			result := result allButFirst: (1 min: result size).
			result first: (100 min: result size) ]
]

{ #category : 'tests' }
LazyStageTest >> testChunked [

	#( 1 3 7 1000 ) do: [ :size |
		self assertStage: [ :seq | seq chunked: size ] eager: [ :input | self chunk: input by: size ] ]
]

{ #category : 'tests' }
LazyStageTest >> testCollect [

	self assertStage: [ :seq | seq collect: [ :x | x -> x ] ] eager: [ :input | input collect: [ :x | x -> x ] ].
	self assertStage: [ :seq | seq collect: [ :x | nil ] ] eager: [ :input | input collect: [ :x | nil ] ]
]

{ #category : 'tests' }
LazyStageTest >> testConcatenation [

	self assertStage: [ :seq | seq , #( 7 nil ) ] eager: [ :input | input , #( 7 nil ) ].
	self assertStage: [ :seq | #( 7 nil ) lazy , seq ] eager: [ :input | #( 7 nil ) , input ].
	self assertStage: [ :seq | LazySequence concat: { seq. #(  ). #( 5 ) lazy. #( 6 ) } ] eager: [ :input | input , #( 5 6 ) ].
	self assertStage: [ :seq | seq , LazySequence empty ] eager: [ :input | input ]
]

{ #category : 'tests' }
LazyStageTest >> testDrop [

	#( 0 1 2 3 999 1000 1001 ) do: [ :n |
		self assertStage: [ :seq | seq drop: n ] eager: [ :input | input allButFirst: (n min: input size) ] ]
]

{ #category : 'tests' }
LazyStageTest >> testDropWhile [

	| predicate |
	predicate := [ :x | x isNil or: [ x < 500 ] ].
	self
		assertStage: [ :seq | seq dropWhile: predicate ]
		eager: [ :input | input allButFirst: (self takeWhile: predicate in: input) size ].
	self assertStage: [ :seq | seq dropWhile: [ :x | true ] ] eager: [ :input | #(  ) ].
	self assertStage: [ :seq | seq dropWhile: [ :x | false ] ] eager: [ :input | input ]
]

{ #category : 'tests' }
LazyStageTest >> testFlatCollect [

	self
		assertStage: [ :seq | seq flatCollect: [ :x | Array with: x with: x ] ]
		eager: [ :input | input flatCollect: [ :x | Array with: x with: x ] ].
	self
		assertStage: [ :seq | seq flatCollect: [ :x | x ifNil: [ #(  ) ] ifNotNil: [ Array new: x \\ 3 withAll: x ] ] ]
		eager: [ :input | input flatCollect: [ :x | x ifNil: [ #(  ) ] ifNotNil: [ Array new: x \\ 3 withAll: x ] ] ].
	self
		assertStage: [ :seq | seq flatCollect: [ :x | (Array with: x) lazy select: [ :y | y notNil ] ] ]
		eager: [ :input | input select: [ :y | y notNil ] ].
	self
		assertStage: [ :seq | seq flatCollect: [ :x | LazyTestSource on: (Array with: x) ] ]
		eager: [ :input | input ]
]

{ #category : 'tests' }
LazyStageTest >> testMisuse [

	self should: [ #( 1 2 ) lazy take: -1 ] raise: LazyError.
	self should: [ #( 1 2 ) lazy take: 1.5 ] raise: LazyError.
	self should: [ #( 1 2 ) lazy drop: -1 ] raise: LazyError.
	self should: [ #( 1 2 ) lazy chunked: 0 ] raise: LazyError.
	self should: [ LazySequence repeat: 1 times: -1 ] raise: LazyError
]

{ #category : 'tests' }
LazyStageTest >> testReject [

	self assertStage: [ :seq | seq reject: [ :x | x isNil or: [ x odd ] ] ] eager: [ :input | input reject: [ :x | x isNil or: [ x odd ] ] ]
]

{ #category : 'tests' }
LazyStageTest >> testSelect [

	self assertStage: [ :seq | seq select: [ :x | x isNil or: [ x odd ] ] ] eager: [ :input | input select: [ :x | x isNil or: [ x odd ] ] ].
	self assertStage: [ :seq | seq select: [ :x | false ] ] eager: [ :input | #(  ) ]
]

{ #category : 'tests' }
LazyStageTest >> testTake [

	#( 0 1 2 3 999 1000 1001 ) do: [ :n |
		self assertStage: [ :seq | seq take: n ] eager: [ :input | input first: (n min: input size) ] ]
]

{ #category : 'tests' }
LazyStageTest >> testTakeWhile [

	| predicate |
	predicate := [ :x | x isNil or: [ x < 500 ] ].
	self assertStage: [ :seq | seq takeWhile: predicate ] eager: [ :input | self takeWhile: predicate in: input ].
	self assertStage: [ :seq | seq takeWhile: [ :x | false ] ] eager: [ :input | #(  ) ].
	self assertStage: [ :seq | seq takeWhile: [ :x | true ] ] eager: [ :input | input ]
]

{ #category : 'tests' }
LazyStageTest >> testTap [

	| seen |
	self inputs do: [ :input |
		self sourceMakers do: [ :make |
			seen := OrderedCollection new.
			self assert: ((make value: input) tap: [ :x | seen add: x ]) asArray equals: input.
			self assert: seen asArray equals: input.
			seen := OrderedCollection new.
			self assert: ((make value: input) tap: [ :x | seen add: x ]) cursor upToEnd equals: input.
			self assert: seen asArray equals: input ] ]
]

{ #category : 'tests' }
LazyStageTest >> testWithIndexCollect [

	self
		assertStage: [ :seq | seq withIndexCollect: [ :x :i | i -> x ] ]
		eager: [ :input | input withIndexCollect: [ :x :i | i -> x ] ]
]

{ #category : 'tests' }
LazyStageTest >> testZip [

	self
		assertStage: [ :seq | seq zip: #( a nil b ) ]
		eager: [ :input | (1 to: (input size min: 3)) collect: [ :i | Array with: (input at: i) with: (#( a nil b ) at: i) ] ].
	self
		assertStage: [ :seq | seq zip: (1 to: 2000) lazy with: [ :x :i | i -> x ] ]
		eager: [ :input | input withIndexCollect: [ :x :i | i -> x ] ].
	self
		assertStage: [ :seq | #( 1 2 3 ) lazy zip: seq ]
		eager: [ :input | (1 to: (input size min: 3)) collect: [ :i | Array with: i with: (input at: i) ] ].
	self
		assertStage: [ :seq | seq zip: (LazyTestSource on: (1 to: 1000) asArray) with: [ :x :i | i -> x ] ]
		eager: [ :input | input withIndexCollect: [ :x :i | i -> x ] ]
]
