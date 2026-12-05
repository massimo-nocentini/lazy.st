"
I check that printing a sequence prints its recipe and never iterates it: no source opens, no block runs, no stream is read.
"
Class {
	#name : 'LazyPrintTest',
	#superclass : 'LazyTestCase',
	#category : 'Lazy-Tests',
	#package : 'Lazy-Tests'
}

{ #category : 'tests' }
LazyPrintTest >> testPrintDoesNotIterate [

	| source stream sequences |
	source := LazyTestSource on: #( 1 2 3 ).
	stream := ReadStream on: #( 1 2 3 ).
	sequences := {
		             source.
		             (source collect: [ :x | self fail ]) take: 2.
		             source zip: source.
		             source , source.
		             LazySequence concat: { source. source }.
		             source flatCollect: [ :x | self fail ].
		             (source select: [ :x | self fail ]) reject: [ :x | self fail ].
		             (((source drop: 1) dropWhile: [ :x | self fail ]) takeWhile: [ :x | self fail ]) chunked: 3.
		             (source tap: [ :x | self fail ]) withIndexCollect: [ :x :i | self fail ].
		             LazySequence generate: [ :end | self fail ].
		             LazySequence iterate: [ :x | self fail ] from: 1.
		             stream lazy.
		             LazySequence repeat: 3 times: 2 }.
	sequences do: [ :each |
		self assert: (each printString beginsWith: 'a LazySequence (').
		each displayString.
		each printStringLimitedTo: 10 ].
	self assert: source opens equals: 0.
	self assert: stream position equals: 0.
	self assert: stream lazy asArray equals: #( 1 2 3 )
]

{ #category : 'tests' }
LazyPrintTest >> testPrintedRecipes [

	self assert: #( 1 2 3 ) lazy printString equals: 'a LazySequence (#(1 2 3) lazy)'.
	self assert: (((1 to: 3) lazy select: [ :x | x odd ]) take: 2) printString equals: 'a LazySequence ((1 to: 3) lazy select: [...] take: 2)'.
	self assert: ((LazySequence from: 5 by: 2) reject: [ :x | x ]) printString equals: 'a LazySequence (LazySequence from: 5 by: 2 reject: [...])'.
	self assert: 7 lazyFrom printString equals: 'a LazySequence (LazySequence from: 7)'.
	self assert: (#( 1 ) lazy , #( 2 )) printString equals: 'a LazySequence ((#(1) lazy) , (#(2) lazy))'.
	self assert: (#( 1 ) lazy zip: #( 2 ) with: [ :a :b | a ]) printString equals: 'a LazySequence (#(1) lazy zip: (#(2) lazy) with: [...])'.
	self assert: ((LazySequence repeat: 0 times: 2) chunked: 3) printString equals: 'a LazySequence (LazySequence repeat: 0 times: 2 chunked: 3)'
]
