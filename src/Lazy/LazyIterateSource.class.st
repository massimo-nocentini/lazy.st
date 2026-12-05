"
I am the source of `LazySequence iterate: aBlock from: seed` (seed, f(seed), f(f(seed)), ...) and of `LazySequence from: n by: step` (n, n + step, ...). I am infinite; aBlock runs when the next element is asked for, never ahead.
"
Class {
	#name : 'LazyIterateSource',
	#superclass : 'LazySequence',
	#instVars : [
		'seed',
		'block',
		'step'
	],
	#category : 'Lazy-Sources',
	#package : 'Lazy',
	#tag : 'Sources'
}

{ #category : 'private' }
LazyIterateSource >> newCursorEnd: anObject [

	^ LazyIterateCursor new setSeed: seed block: self nextBlock end: anObject
]

{ #category : 'private' }
LazyIterateSource >> nextBlock [

	| increment |
	block ifNotNil: [ ^ block ].
	increment := step.
	^ [ :each | each + increment ]
]

{ #category : 'printing' }
LazyIterateSource >> printRecipeOn: aStream [

	block
		ifNil: [
			aStream
				nextPutAll: 'LazySequence from: ';
				print: seed.
			step = 1 ifFalse: [
				aStream
					nextPutAll: ' by: ';
					print: step ] ]
		ifNotNil: [
			aStream
				nextPutAll: 'LazySequence iterate: [...] from: ';
				nextPutAll: (seed printStringLimitedTo: 40) ]
]

{ #category : 'private' }
LazyIterateSource >> pushInto: aBlock [

	| each next |
	each := seed.
	block
		ifNil: [
			[
			aBlock value: each.
			each := each + step ] repeat ]
		ifNotNil: [ :function |
			next := function.
			[
			aBlock value: each.
			each := next value: each ] repeat ]
]

{ #category : 'initialization' }
LazyIterateSource >> setSeed: anObject block: aBlock [

	seed := anObject.
	block := aBlock
]

{ #category : 'initialization' }
LazyIterateSource >> setSeed: aNumber step: aStep [

	seed := aNumber.
	step := aStep
]
