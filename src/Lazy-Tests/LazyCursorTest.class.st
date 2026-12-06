"
I check LazyCursor: next, nextIfEnd:, atEnd, peek, next:, do:, upToEnd, close and isClosed, with nil elements and at the end.
"
Class {
	#name : 'LazyCursorTest',
	#superclass : 'LazyTestCase',
	#category : 'Lazy-Tests',
	#package : 'Lazy-Tests'
}

{ #category : 'tests' }
LazyCursorTest >> testAtEndAndPeek [

	| cursor |
	cursor := #( nil 2 ) lazy cursor.
	self deny: cursor atEnd.
	self assert: cursor peek isNil.
	self assert: (cursor nextIfEnd: [ #end ]) isNil.
	self assert: cursor peek equals: 2.
	self deny: cursor atEnd.
	self assert: cursor next equals: 2.
	self assert: cursor atEnd.
	self assert: cursor peek isNil.
	self assert: (cursor nextIfEnd: [ #end ]) equals: #end.
	self assert: cursor isClosed
]

{ #category : 'tests' }
LazyCursorTest >> testCloseEndsTheCursor [

	| cursor |
	cursor := (1 to: 10) lazy cursor.
	self assert: cursor next equals: 1.
	self deny: cursor atEnd.
	cursor close.
	self assert: cursor isClosed.
	self assert: cursor atEnd.
	self assert: cursor next isNil.
	self assert: cursor upToEnd equals: #(  ).
	self assert: (cursor next: 3) equals: #(  ).
	cursor close.
	self assert: cursor isClosed
]

{ #category : 'tests' }
LazyCursorTest >> testDoReadsTheRest [

	| cursor seen |
	cursor := (1 to: 5) lazy cursor.
	cursor next; next.
	seen := OrderedCollection new.
	cursor do: [ :x | seen add: x ].
	self assert: seen asArray equals: #( 3 4 5 ).
	self assert: cursor isClosed.
	self assert: cursor next isNil
]

{ #category : 'tests' }
LazyCursorTest >> testNext [

	| cursor |
	cursor := #( 1 nil 3 ) lazy cursor.
	self assert: cursor next equals: 1.
	self assert: cursor next isNil.
	self deny: cursor isClosed.
	self assert: cursor next equals: 3.
	self assert: cursor next isNil.
	self assert: cursor isClosed.
	self assert: cursor next isNil
]

{ #category : 'tests' }
LazyCursorTest >> testNextColon [

	| cursor |
	cursor := (1 to: 5) lazy cursor.
	self assert: (cursor next: 2) equals: #( 1 2 ).
	self assert: (cursor next: 0) equals: #(  ).
	self assert: (cursor next: 10) equals: #( 3 4 5 ).
	self assert: cursor isClosed.
	cursor := 1 lazyFrom cursor.
	self assert: (cursor next: 3) equals: #( 1 2 3 ).
	cursor close
]

{ #category : 'tests' }
LazyCursorTest >> testNextColonNeedsACount [
	"next: takes an integer >= 0, as take: and first: do"

	| cursor |
	cursor := (1 to: 5) lazy cursor.
	self should: [ cursor next: -1 ] raise: LazyError.
	self should: [ cursor next: 1.5 ] raise: LazyError.
	self should: [ cursor next: nil ] raise: LazyError.
	self assert: (cursor next: 2) equals: #( 1 2 ).
	cursor close
]

{ #category : 'tests' }
LazyCursorTest >> testOnAStreamSourceConsumesIt [
	"LazyCursor on: a once-only sequence over a stream consumes it, as its cursor terminal does: a second terminal signals LazyAlreadyConsumed"

	| sequence cursor |
	sequence := (ReadStream on: #( 1 2 3 4 5 )) lazy.
	cursor := LazyCursor on: sequence.
	self assert: cursor next equals: 1.
	self should: [ sequence asArray ] raise: LazyAlreadyConsumed.
	self should: [ LazyCursor on: sequence ] raise: LazyAlreadyConsumed.
	self should: [ sequence cursor ] raise: LazyAlreadyConsumed.
	self assert: cursor upToEnd equals: #( 2 3 4 5 )
]

{ #category : 'tests' }
LazyCursorTest >> testPrintDoesNotRead [

	| log cursor |
	log := OrderedCollection new.
	cursor := (#( 1 2 ) lazy collect: [ :x | log add: x. x ]) cursor.
	cursor printString.
	self assert: log isEmpty.
	cursor upToEnd.
	self assert: (cursor printString includesSubstring: 'end')
]

{ #category : 'tests' }
LazyCursorTest >> testUpToEnd [

	self inputs do: [ :input |
		| cursor |
		cursor := input lazy cursor.
		self assert: cursor upToEnd equals: input.
		self assert: cursor isClosed.
		self assert: cursor upToEnd equals: #(  ) ]
]
