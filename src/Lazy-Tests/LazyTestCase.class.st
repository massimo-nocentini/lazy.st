"
I am the abstract superclass of the tests of Lazy: the inputs (0, 1, 2 and 1000 elements, and nil elements), the sources that read them (a collection, a LazyTestSource, a stream, a generate: block, a concatenation, a native batch source (LazyFakeBatchSpec), an identity stage), and the comparison of the pull path, the push path and Pharo's eager collections.
"
Class {
	#name : 'LazyTestCase',
	#superclass : 'TestCase',
	#category : 'Lazy-Tests',
	#package : 'Lazy-Tests'
}

{ #category : 'testing' }
LazyTestCase class >> isAbstract [

	^ self == LazyTestCase
]

{ #category : 'helpers' }
LazyTestCase >> assertStage: aStageBlock eager: anEagerBlock [
	"For every input and every source: the push path (asArray), the pull path (cursor upToEnd) and a nextIfEnd: loop of aStageBlock value: (the source) answer what anEagerBlock answers for the input"

	self inputs do: [ :input |
		| expected |
		expected := (anEagerBlock value: input) asArray.
		self sourceMakers do: [ :make |
			self
				assert: (aStageBlock value: (make value: input)) asArray equals: expected;
				assert: (aStageBlock value: (make value: input)) cursor upToEnd equals: expected;
				assert: (self nextIfEndAll: (aStageBlock value: (make value: input)) cursor) equals: expected ] ]
]

{ #category : 'helpers' }
LazyTestCase >> chunk: anArray by: anInteger [

	^ (1 to: anArray size by: anInteger) asArray collect: [ :start |
		  anArray copyFrom: start to: (start + anInteger - 1 min: anArray size) ]
]

{ #category : 'helpers' }
LazyTestCase >> generatorOn: anArray [
	"A generate: block that answers the elements of anArray, then end"

	| index |
	index := 0.
	^ [ :end |
	  index < anArray size
		  ifTrue: [ anArray at: (index := index + 1) ]
		  ifFalse: [ end ] ]
]

{ #category : 'helpers' }
LazyTestCase >> inputs [

	^ {
		  #(  ).
		  #( 1 ).
		  #( 1 2 ).
		  (1 to: 1000) asArray.
		  #( nil 1 nil 2 nil 3 nil nil 4 ) }
]

{ #category : 'helpers' }
LazyTestCase >> nextIfEndAll: aCursor [
	"The elements of aCursor read by nextIfEnd: (nil can be one)"

	| end elements each |
	end := Object new.
	elements := OrderedCollection new.
	[ (each := aCursor nextIfEnd: [ end ]) == end ] whileFalse: [ elements add: each ].
	^ elements asArray
]

{ #category : 'helpers' }
LazyTestCase >> numbers [
	"The inputs without nil"

	^ self inputs reject: [ :each | each includes: nil ]
]

{ #category : 'helpers' }
LazyTestCase >> sourceMakers [
	"Blocks that make a fresh sequence of the elements of an Array, each from another kind of source"

	^ {
		  [ :input | input lazy ].
		  [ :input | LazyTestSource on: input ].
		  [ :input | (ReadStream on: input) lazy ].
		  [ :input | LazySequence generate: (self generatorOn: input) ].
		  [ :input | (input first: input size // 2) lazy , (input allButFirst: input size // 2) ].
		  [ :input | (LazyFakeBatchSpec on: input batchSize: 2) sequence ].
		  [ :input | input lazy collect: [ :each | each ] ] }
]

{ #category : 'helpers' }
LazyTestCase >> takeWhile: aBlock in: anArray [

	| index |
	index := anArray findFirst: [ :each | (aBlock value: each) not ].
	index = 0 ifTrue: [ ^ anArray copy ].
	^ anArray first: index - 1
]
