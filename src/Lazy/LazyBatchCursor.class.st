"
I am the cursor of an `opening:` source: I flatten the batches of a batch source (`nextBatch`: a non-empty sequenceable collection, or nil at the end) into elements, one `nextBatch` when the current batch is exhausted (pull, `basicNext`), and I evaluate a block with the elements of each batch (push, `pushBatchesInto:`). A failure of the source is signalled by its `nextBatch`, after the elements before it: at the pull that would answer the failed element. When the source can skip a failure (`canSkipFailed`) and a `skipFailed:` stage of my chain covers it, the stage skips it (see `LazyStageCursor>>skipFailure:above:`). `close` closes the batch source (once).
"
Class {
	#name : 'LazyBatchCursor',
	#superclass : 'LazyStageCursor',
	#instVars : [
		'batch',
		'index',
		'size',
		'done',
		'skippable'
	],
	#category : 'Lazy-Cursors',
	#package : 'Lazy',
	#tag : 'Cursors'
}

{ #category : 'private' }
LazyBatchCursor >> basicClose [

	batch := #(  ).
	size := index := 0.
	super basicClose
]

{ #category : 'reading' }
LazyBatchCursor >> basicNext [

	index < size ifTrue: [
		index := index + 1.
		^ batch at: index ].
	^ self nextFromNewBatch
]

{ #category : 'private' }
LazyBatchCursor >> fetchBatch [
	"The next batch of my source, or nil at its end; when the source can skip its failures, a failure is handed to the skipFailed: stage of my chain that covers it"

	| fetching |
	skippable ifFalse: [ ^ source nextBatch ].
	fetching := thisContext.
	^ [ source nextBatch ]
		  on: Error
		  do: [ :error | self skipFailure: error above: fetching ]
]

{ #category : 'private' }
LazyBatchCursor >> nextFromNewBatch [
	"The first element of the next non-empty batch, or end"

	| next |
	done ifTrue: [ ^ end ].
	[
	next := self fetchBatch.
	next ifNil: [
		done := true.
		batch := #(  ).
		size := index := 0.
		^ end ].
	next isEmpty ] whileTrue.
	batch := next.
	size := next size.
	index := 1.
	^ next at: 1
]

{ #category : 'private' }
LazyBatchCursor >> pushBatchesInto: aBlock [
	"Evaluate aBlock with each element of each batch, to the end of my source (the push path; the caller closes me)"

	| next |
	done ifTrue: [ ^ self ].
	[ (next := self fetchBatch) notNil ] whileTrue: [ next do: aBlock ].
	done := true
]

{ #category : 'initialization' }
LazyBatchCursor >> setSource: aBatchSource end: anObject [

	source := aBatchSource.
	end := anObject.
	batch := #(  ).
	size := index := 0.
	done := false.
	skippable := (aBatchSource respondsTo: #canSkipFailed) and: [ aBatchSource canSkipFailed == true ]
]
