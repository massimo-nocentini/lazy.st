"
I check that the end object of a chain never leaks: no block of a stage receives it, the public cursor answers nil (or the value of the block of nextIfEnd:) instead, the block of generate: gets an end object of its own, and an end object of one chain is an ordinary element of another.
"
Class {
	#name : 'LazySentinelTest',
	#superclass : 'LazyTestCase',
	#category : 'Lazy-Tests',
	#package : 'Lazy-Tests'
}

{ #category : 'tests' }
LazySentinelTest >> testEndOfAChainIsAnElementOfAnother [

	| cursor end elements |
	cursor := #( 1 ) lazy cursor.
	end := cursor instVarNamed: 'end'.
	elements := { 1. end. nil. 2 }.
	self sourceMakers do: [ :make |
		self assert: (make value: elements) asArray equals: elements.
		self assert: (make value: elements) cursor upToEnd equals: elements.
		self assert: (self nextIfEndAll: (make value: elements) cursor) equals: elements.
		self assert: ((make value: elements) select: [ :x | x == end ]) count equals: 1 ].
	cursor close
]

{ #category : 'tests' }
LazySentinelTest >> testGenerateGetsAnEndOfItsOwn [

	| markers cursor |
	markers := OrderedCollection new.
	cursor := (LazySequence generate: [ :end |
		           markers add: end.
		           markers size < 3
			           ifTrue: [ markers size ]
			           ifFalse: [ end ] ]) cursor.
	self assert: cursor upToEnd equals: #( 1 2 ).
	self deny: markers first == (cursor instVarNamed: 'end').
	self assert: (markers allSatisfy: [ :each | each == markers first ])
]

{ #category : 'tests' }
LazySentinelTest >> testNoBlockSeesTheEnd [

	| seen check |
	self inputs do: [ :input |
		self sourceMakers do: [ :make |
			seen := OrderedCollection new.
			check := [ :x | seen add: x. x ].
			{
				[ :seq | seq collect: check ].
				[ :seq | seq select: [ :x | check value: x. true ] ].
				[ :seq | seq reject: [ :x | check value: x. false ] ].
				[ :seq | seq takeWhile: [ :x | check value: x. true ] ].
				[ :seq | seq dropWhile: [ :x | check value: x. false ] ].
				[ :seq | seq tap: check ].
				[ :seq | seq withIndexCollect: [ :x :i | check value: x ] ].
				[ :seq | seq flatCollect: [ :x | Array with: (check value: x) ] ].
				[ :seq | seq zip: (1 to: 2000) lazy with: [ :a :b | check value: a ] ].
				[ :seq | (1 to: 2000) lazy zip: seq with: [ :a :b | check value: b ] ].
				[ :seq | (seq chunked: 2) collect: [ :chunk | chunk do: check. chunk ] ] } do: [ :stage |
				(stage value: (make value: input)) asArray.
				(stage value: (make value: input)) cursor upToEnd.
				self nextIfEndAll: (stage value: (make value: input)) cursor ].
			self assert: (seen allSatisfy: [ :x | x isNil or: [ x isInteger ] ]) ] ]
]

{ #category : 'tests' }
LazySentinelTest >> testTheCursorAnswersNilAtTheEnd [

	| cursor |
	cursor := ((1 to: 3) lazy select: [ :x | x > 5 ]) cursor.
	self assert: cursor next isNil.
	self assert: (cursor nextIfEnd: [ #end ]) equals: #end.
	self assert: cursor upToEnd equals: #(  ).
	cursor := { #( 1 ) lazy cursor. #(  ) lazy cursor } lazy.
	self assert: (cursor collect: [ :each | each next ]) asArray equals: #( 1 nil )
]
