"
I am the cursor of an `openingCursor:` source: the values of my source's `next` until it answers nil (its end; nil cannot be an element). When the source can skip a failure (`canSkipFailed`) and a `skipFailed:` stage of my chain covers it, the stage skips it. `close` closes the source (once).
"
Class {
	#name : 'LazyOpenedCursor',
	#superclass : 'LazyStageCursor',
	#instVars : [
		'done',
		'skippable'
	],
	#category : 'Lazy-Cursors',
	#package : 'Lazy',
	#tag : 'Cursors'
}

{ #category : 'reading' }
LazyOpenedCursor >> basicNext [

	| each |
	done ifTrue: [ ^ end ].
	each := skippable
		        ifTrue: [ self fetchSkipping ]
		        ifFalse: [ source next ].
	each ifNil: [
		done := true.
		^ end ].
	^ each
]

{ #category : 'private' }
LazyOpenedCursor >> fetchSkipping [
	"The next element of my source, or nil; a failure is handed to the skipFailed: stage of my chain that covers it"

	| fetching |
	fetching := thisContext.
	^ [ source next ]
		  on: Error
		  do: [ :error | self skipFailure: error above: fetching ]
]

{ #category : 'initialization' }
LazyOpenedCursor >> setSource: aCursor end: anObject [

	source := aCursor.
	end := anObject.
	done := false.
	skippable := (aCursor respondsTo: #canSkipFailed) and: [ aCursor canSkipFailed == true ]
]
