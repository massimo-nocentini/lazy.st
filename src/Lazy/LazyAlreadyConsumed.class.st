"
I am signalled when a once-only source (`aStream lazy`, a native cursor wrapped by a `Lazy-` package) is opened a second time: what it reads was consumed by the first terminal, whose selector I name (`consumer`). A probing terminal (`isEmpty`, `notEmpty`, `ifEmpty:`, `first`) consumes it too; to probe it and read it, use one cursor:

	| c |
	c := seq cursor.
	c atEnd ifFalse: [ c do: [ :each | ... ] ]
"
Class {
	#name : 'LazyAlreadyConsumed',
	#superclass : 'LazyError',
	#instVars : [
		'sequence',
		'consumer'
	],
	#category : 'Lazy-Errors',
	#package : 'Lazy',
	#tag : 'Errors'
}

{ #category : 'private' }
LazyAlreadyConsumed class >> terminalIn: aContext [
	"The selector of the innermost terminal of a LazySequence in the sender chain of aContext (or of the terminal of the same sequence that sent it, as notEmpty sends isEmpty), or nil"

	| context terminals isTerminal |
	terminals := LazySequence terminalSelectors.
	isTerminal := [ :each | each isBlockContext not and: [ (terminals includes: each selector) and: [ each receiver isKindOf: LazySequence ] ] ].
	context := aContext.
	[ context notNil ] whileTrue: [
		(isTerminal value: context) ifTrue: [
			[ context sender notNil and: [ context sender receiver == context receiver and: [ isTerminal value: context sender ] ] ]
				whileTrue: [ context := context sender ].
			^ context selector ].
		context := context sender ].
	^ nil
]

{ #category : 'accessing' }
LazyAlreadyConsumed >> consumer [
	"The selector of the terminal that consumed the source first (nil when it was not a terminal of LazySequence)"

	^ consumer
]

{ #category : 'accessing' }
LazyAlreadyConsumed >> messageText [

	^ messageText ifNil: [
		  String streamContents: [ :stream |
			  stream nextPutAll: 'a once-only source was already consumed'.
			  consumer ifNotNil: [ :name |
				  stream
					  nextPutAll: ' by ';
					  print: name ].
			  stream
				  nextPutAll: ': ';
				  print: sequence;
				  nextPutAll: '; to probe it and read it, use one cursor: c := seq cursor. c atEnd ifFalse: [ c do: [ :each | ... ] ]' ] ]
]

{ #category : 'accessing' }
LazyAlreadyConsumed >> sequence [
	"The once-only source"

	^ sequence
]

{ #category : 'initialization' }
LazyAlreadyConsumed >> sequence: aSequence consumer: aSelectorOrNil [

	sequence := aSequence.
	consumer := aSelectorOrNil
]
