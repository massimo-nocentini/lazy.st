"
I am the failure of a LazyFakeBatchSource at an element (`index`), as a native producer's error (a malformed CSV record, a failing row).
"
Class {
	#name : 'LazyFakeFailure',
	#superclass : 'Error',
	#instVars : [
		'index'
	],
	#category : 'Lazy-Tests',
	#package : 'Lazy-Tests'
}

{ #category : 'accessing' }
LazyFakeFailure >> index [

	^ index
]

{ #category : 'accessing' }
LazyFakeFailure >> index: anInteger [

	index := anInteger
]

{ #category : 'accessing' }
LazyFakeFailure >> messageText [

	^ messageText ifNil: [ 'fake failure at ' , index printString ]
]
