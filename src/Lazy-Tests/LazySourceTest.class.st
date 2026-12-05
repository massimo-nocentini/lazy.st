"
I check the sources: what they answer, which ones can be iterated again, and the once-only ones (a second terminal signals LazyAlreadyConsumed, which names the first; probing terminals consume them; one cursor probes and reads).
"
Class {
	#name : 'LazySourceTest',
	#superclass : 'LazyTestCase',
	#category : 'Lazy-Tests',
	#package : 'Lazy-Tests'
}

{ #category : 'helpers' }
LazySourceTest >> assertReiterable: aSequence equals: anArray [

	self assert: aSequence asArray equals: anArray.
	self assert: aSequence asArray equals: anArray.
	self assert: aSequence cursor upToEnd equals: anArray.
	self assert: aSequence count equals: anArray size
]

{ #category : 'helpers' }
LazySourceTest >> consumerOf: aBlock [
	"The consumer that the LazyAlreadyConsumed of aBlock names"

	^ [
	  aBlock value.
	  nil ]
		  on: LazyAlreadyConsumed
		  do: [ :error | error return: error consumer ]
]

{ #category : 'tests' }
LazySourceTest >> testCollections [

	self assertReiterable: #( 3 1 2 ) lazy equals: #( 3 1 2 ).
	self assertReiterable: (1 to: 10 by: 3) lazy equals: #( 1 4 7 10 ).
	self assertReiterable: 'abc' lazy equals: #( $a $b $c ).
	self assertReiterable: (OrderedCollection withAll: #( 1 nil 2 )) lazy equals: #( 1 nil 2 ).
	self assert: (Set withAll: #( 1 2 3 )) lazy asArray asSet equals: #( 1 2 3 ) asSet.
	self assert: (Set withAll: #( 1 2 3 )) lazy cursor upToEnd asSet equals: #( 1 2 3 ) asSet.
	self assert: (Dictionary newFrom: { 1 -> #a. 2 -> #b }) lazy asArray asSet equals: #( a b ) asSet.
	self assert: (Dictionary newFrom: { 1 -> #a. 2 -> #b }) lazy cursor upToEnd asSet equals: #( a b ) asSet.
	self assert: (LazySequence on: #( 1 2 )) asArray equals: #( 1 2 ).
	self assertReiterable: LazySequence empty equals: #(  )
]

{ #category : 'tests' }
LazySourceTest >> testIntervals [
	"An Interval answers by pull what its do: answers, whichever cursor reads it (LazyIntervalCursor for an ascending one of integers)"

	| intervals |
	intervals := {
		             (1 to: 0).
		             (1 to: 1).
		             (1 to: 10).
		             (1 to: 10 by: 3).
		             (1 to: 11 by: 5).
		             (-3 to: 3).
		             (1 to: 5.5).
		             (10 to: 1 by: -3).
		             (5 to: 1 by: -1).
		             (0 to: 1 by: 1 / 3).
		             (0.0 to: 1.0 by: 0.1).
		             (1 / 2 to: 7 / 2) }.
	intervals do: [ :interval |
		| expected |
		expected := Array new: interval size streamContents: [ :stream | interval do: [ :each | stream nextPut: each ] ].
		self assertReiterable: interval lazy equals: expected.
		self assert: ((interval lazy collect: [ :x | x ]) take: 3) cursor upToEnd equals: (expected first: (3 min: expected size)) ].
	self assert: ((1 to: 10) lazy newCursorEnd: Object new) class equals: LazyIntervalCursor.
	self assert: ((10 to: 1 by: -1) lazy newCursorEnd: Object new) class equals: LazyIndexCursor.
	self assert: ((0.0 to: 1.0 by: 0.1) lazy newCursorEnd: Object new) class equals: LazyIndexCursor
]

{ #category : 'tests' }
LazySourceTest >> testCollectionReadAtEachStep [

	| elements cursor |
	elements := OrderedCollection withAll: #( 1 2 ).
	cursor := elements lazy cursor.
	self assert: cursor next equals: 1.
	elements add: 3.
	self assert: cursor upToEnd equals: #( 2 3 )
]

{ #category : 'tests' }
LazySourceTest >> testConcatenation [

	self assertReiterable: #( 1 ) lazy , #( 2 3 ) , (4 to: 5) equals: #( 1 2 3 4 5 ).
	self assertReiterable: (LazySequence concat: #( #( 1 ) #(  ) #( 2 ) )) equals: #( 1 2 ).
	self assertReiterable: (LazySequence concat: #(  )) equals: #(  )
]

{ #category : 'tests' }
LazySourceTest >> testFrom [

	self assert: ((LazySequence from: 5) take: 3) asArray equals: #( 5 6 7 ).
	self assert: ((LazySequence from: 5 by: -2) take: 3) asArray equals: #( 5 3 1 ).
	self assert: ((LazySequence from: 1/2 by: 1/2) take: 3) cursor upToEnd equals: { 1/2. 1. 3/2 }.
	self assertReiterable: (10 lazyFrom take: 4) equals: #( 10 11 12 13 )
]

{ #category : 'tests' }
LazySourceTest >> testGenerate [

	| sequence calls |
	sequence := LazySequence generate: (self generatorOn: #( 1 nil 3 )).
	self assert: sequence asArray equals: #( 1 nil 3 ).
	"the block keeps its own state: a second iteration continues from it"
	self assert: sequence asArray equals: #(  ).
	calls := 0.
	sequence := LazySequence generate: [ :end |
		            calls := calls + 1.
		            calls <= 3
			            ifTrue: [ calls ]
			            ifFalse: [ end ] ].
	self assert: (sequence take: 2) cursor upToEnd equals: #( 1 2 ).
	self assert: calls equals: 2
]

{ #category : 'tests' }
LazySourceTest >> testIterate [

	| calls sequence |
	calls := 0.
	sequence := LazySequence iterate: [ :x |
		            calls := calls + 1.
		            x * 2 ] from: 1.
	self assert: (sequence take: 5) asArray equals: #( 1 2 4 8 16 ).
	self assert: calls equals: 4.
	calls := 0.
	self assert: (sequence take: 5) cursor upToEnd equals: #( 1 2 4 8 16 ).
	self assert: calls equals: 4.
	self assertReiterable: (sequence take: 3) equals: #( 1 2 4 )
]

{ #category : 'tests' }
LazySourceTest >> testOnceOnlyStream [

	| sequence |
	sequence := (ReadStream on: #( 1 nil 3 )) lazy.
	self assert: sequence asArray equals: #( 1 nil 3 ).
	self should: [ sequence asArray ] raise: LazyAlreadyConsumed.
	self should: [ sequence cursor ] raise: LazyAlreadyConsumed.
	self should: [ (sequence collect: [ :x | x ]) do: [ :x | ] ] raise: LazyAlreadyConsumed.
	self assert: (self consumerOf: [ sequence asArray ]) equals: #asArray.
	sequence := LazySequence fromStream: (ReadStream on: #( 1 2 )).
	self assert: (self consumerOf: [ (sequence select: [ :x | true ]) first: 1 ]) isNil.
	self assert: (self consumerOf: [ sequence count ]) equals: #first:
]

{ #category : 'tests' }
LazySourceTest >> testOnceOnlyMessage [

	| sequence message |
	sequence := (ReadStream on: #( 1 2 )) lazy.
	sequence isEmpty.
	message := [
	           sequence do: [ :x | ].
	           nil ]
		           on: LazyAlreadyConsumed
		           do: [ :error | error return: error messageText ].
	self assert: (message includesSubstring: '#isEmpty').
	self assert: (message includesSubstring: 'cursor')
]

{ #category : 'tests' }
LazySourceTest >> testProbingConsumesOnceOnly [

	#( #isEmpty #notEmpty #first ) do: [ :probe |
		| sequence |
		sequence := (ReadStream on: #( 1 2 )) lazy.
		sequence perform: probe.
		self assert: (self consumerOf: [ sequence do: [ :x | ] ]) equals: probe ].
	self assert: (self consumerOf: [
			 | sequence |
			 sequence := (ReadStream on: #( 1 2 )) lazy.
			 sequence ifEmpty: [ nil ].
			 sequence asArray ]) equals: #ifEmpty:
]

{ #category : 'tests' }
LazySourceTest >> testProbeWithOneCursor [

	| sequence cursor seen |
	sequence := (ReadStream on: #( 1 2 3 )) lazy.
	cursor := sequence cursor.
	seen := OrderedCollection new.
	cursor atEnd ifFalse: [ cursor do: [ :x | seen add: x ] ].
	self assert: seen asArray equals: #( 1 2 3 ).
	self assert: cursor isClosed.
	sequence := (ReadStream on: #(  )) lazy.
	cursor := sequence cursor.
	self assert: cursor atEnd
]

{ #category : 'tests' }
LazySourceTest >> testRepeat [

	self assert: ((LazySequence repeat: #a) take: 3) asArray equals: #( a a a ).
	self assertReiterable: (LazySequence repeat: nil times: 3) equals: #( nil nil nil ).
	self assertReiterable: (LazySequence repeat: 1 times: 0) equals: #(  )
]

{ #category : 'tests' }
LazySourceTest >> testStageRecipesAreReiterable [

	| sequence |
	sequence := ((1 to: 20) lazy select: [ :x | x odd ]) collect: [ :x | x * x ].
	self assertReiterable: (sequence take: 3) equals: #( 1 9 25 ).
	self assertReiterable: (sequence zip: sequence) equals: ((1 to: 20 by: 2) collect: [ :x | Array with: x * x with: x * x ]) asArray.
	self assertReiterable: (#( 1 2 ) lazy flatCollect: [ :x | sequence take: x ]) equals: #( 1 1 9 )
]

{ #category : 'tests' }
LazySourceTest >> testStreamReadAsItIs [

	| stream |
	stream := ReadStream on: #( 1 2 3 4 ).
	stream next.
	self assert: (stream lazy take: 2) asArray equals: #( 2 3 ).
	self assert: stream next equals: 4
]
