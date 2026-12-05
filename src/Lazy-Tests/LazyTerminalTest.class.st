"
I check the terminals against Pharo's eager collections, on 0, 1, 2 and 1000 elements and on nil elements, from every kind of source, and their answers on an empty sequence.
"
Class {
	#name : 'LazyTerminalTest',
	#superclass : 'LazyTestCase',
	#category : 'Lazy-Tests',
	#package : 'Lazy-Tests'
}

{ #category : 'helpers' }
LazyTerminalTest >> assertTerminal: aTerminalBlock eager: anEagerBlock [

	self assertTerminal: aTerminalBlock eager: anEagerBlock inputs: self inputs
]

{ #category : 'helpers' }
LazyTerminalTest >> assertTerminal: aTerminalBlock eager: anEagerBlock inputs: someInputs [

	someInputs do: [ :input |
		| expected |
		expected := anEagerBlock value: input.
		self sourceMakers do: [ :make | self assert: (aTerminalBlock value: (make value: input)) equals: expected ] ]
]

{ #category : 'tests' }
LazyTerminalTest >> testAs [

	self assertTerminal: [ :seq | seq as: Set ] eager: [ :input | input asSet ].
	self assertTerminal: [ :seq | seq as: OrderedCollection ] eager: [ :input | input asOrderedCollection ].
	self assertTerminal: [ :seq | seq as: Array ] eager: [ :input | input ].
	self assertTerminal: [ :seq | seq asOrderedCollection ] eager: [ :input | input asOrderedCollection ].
	self assertTerminal: [ :seq | seq asArray ] eager: [ :input | input ]
]

{ #category : 'tests' }
LazyTerminalTest >> testCount [

	self assertTerminal: [ :seq | seq count ] eager: [ :input | input size ].
	self assertTerminal: [ :seq | seq count: [ :x | x isNil ] ] eager: [ :input | input count: [ :x | x isNil ] ]
]

{ #category : 'tests' }
LazyTerminalTest >> testDetect [

	self
		assertTerminal: [ :seq | seq detect: [ :x | x notNil and: [ x >= 2 ] ] ifNone: [ #none ] ]
		eager: [ :input | input detect: [ :x | x notNil and: [ x >= 2 ] ] ifNone: [ #none ] ].
	self assertTerminal: [ :seq | seq detect: [ :x | x isNil ] ifNone: [ #none ] ] eager: [ :input | input detect: [ :x | x isNil ] ifNone: [ #none ] ].
	self assert: ((1 to: 10) lazy detect: [ :x | x > 3 ]) equals: 4.
	self should: [ (1 to: 10) lazy detect: [ :x | x > 30 ] ] raise: NotFound.
	self should: [ LazySequence empty detect: [ :x | true ] ] raise: NotFound
]

{ #category : 'tests' }
LazyTerminalTest >> testDo [

	self
		assertTerminal: [ :seq |
			| seen |
			seen := OrderedCollection new.
			seq do: [ :x | seen add: x ].
			seen asArray ]
		eager: [ :input | input ]
]

{ #category : 'tests' }
LazyTerminalTest >> testEmptyAnswers [

	self should: [ LazySequence empty first ] raise: CollectionIsEmpty.
	self should: [ LazySequence empty sum ] raise: CollectionIsEmpty.
	self should: [ LazySequence empty max ] raise: CollectionIsEmpty.
	self should: [ LazySequence empty min ] raise: CollectionIsEmpty.
	self assert: (LazySequence empty sum: [ :x | x ]) equals: 0.
	self assert: (LazySequence empty first: 3) equals: #(  ).
	self assert: (LazySequence empty inject: 7 into: [ :a :b | a + b ]) equals: 7.
	self assert: LazySequence empty count equals: 0.
	self assert: LazySequence empty asArray equals: #(  )
]

{ #category : 'tests' }
LazyTerminalTest >> testEmptiness [

	self assertTerminal: [ :seq | seq isEmpty ] eager: [ :input | input isEmpty ].
	self assertTerminal: [ :seq | seq notEmpty ] eager: [ :input | input notEmpty ].
	self assertTerminal: [ :seq | (seq ifEmpty: [ #empty ]) == seq ] eager: [ :input | input notEmpty ].
	self assert: (LazySequence empty ifEmpty: [ #empty ]) equals: #empty
]

{ #category : 'tests' }
LazyTerminalTest >> testFirst [

	self assertTerminal: [ :seq | seq first ] eager: [ :input | input first ] inputs: (self inputs reject: [ :each | each isEmpty ]).
	#( 0 1 2 3 1000 1001 ) do: [ :n |
		self assertTerminal: [ :seq | seq first: n ] eager: [ :input | input first: (n min: input size) ] ].
	self assert: (1 lazyFrom first: 3) equals: #( 1 2 3 ).
	self should: [ #( 1 ) lazy first: -1 ] raise: LazyError
]

{ #category : 'tests' }
LazyTerminalTest >> testInject [

	self assertTerminal: [ :seq | seq inject: 0 into: [ :sum :x | sum + (x ifNil: [ 100 ]) ] ] eager: [ :input | input inject: 0 into: [ :sum :x | sum + (x ifNil: [ 100 ]) ] ].
	self assertTerminal: [ :seq | seq inject: #(  ) into: [ :all :x | all , (Array with: x) ] ] eager: [ :input | input ]
]

{ #category : 'tests' }
LazyTerminalTest >> testIncludes [

	self assertTerminal: [ :seq | seq includes: nil ] eager: [ :input | input includes: nil ].
	self assertTerminal: [ :seq | seq includes: 2 ] eager: [ :input | input includes: 2 ].
	self assertTerminal: [ :seq | seq includes: 1001 ] eager: [ :input | input includes: 1001 ]
]

{ #category : 'tests' }
LazyTerminalTest >> testSatisfy [

	| predicates |
	predicates := { [ :x | x isNil ]. [ :x | x notNil ]. [ :x | x = 2 ]. [ :x | true ]. [ :x | false ] }.
	predicates do: [ :predicate |
		self assertTerminal: [ :seq | seq anySatisfy: predicate ] eager: [ :input | input anySatisfy: predicate ].
		self assertTerminal: [ :seq | seq allSatisfy: predicate ] eager: [ :input | input allSatisfy: predicate ].
		self assertTerminal: [ :seq | seq noneSatisfy: predicate ] eager: [ :input | input noneSatisfy: predicate ] ]
]

{ #category : 'tests' }
LazyTerminalTest >> testSumMaxMin [

	| nonEmpty |
	nonEmpty := self numbers reject: [ :each | each isEmpty ].
	self assertTerminal: [ :seq | seq sum ] eager: [ :input | input sum ] inputs: nonEmpty.
	self assertTerminal: [ :seq | seq sum: [ :x | x * 2 ] ] eager: [ :input | input sum: [ :x | x * 2 ] ] inputs: self numbers.
	self assertTerminal: [ :seq | seq max ] eager: [ :input | input max ] inputs: nonEmpty.
	self assertTerminal: [ :seq | seq min ] eager: [ :input | input min ] inputs: nonEmpty.
	self assert: { 1 @ 5. 2 @ 3 } lazy sum equals: 3 @ 8
]
