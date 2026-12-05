"
I am the stage `skipFailed: exceptions` and `skipFailed: exceptions do: aBlock`: my source's elements, where a failure of a native source of my chain that `exceptions` handles (`handles:`) is skipped instead of signalled, when the source can skip it (`canSkipFailed`, as SimdCSV's reader): aBlock is evaluated with the error (`cull:`), the source passes the failed element (`skipFailed`) and the reading goes on after it. A source that cannot skip (SQLite's cursor: a failure resets its statement; PCRE2's scan) lets the error pass unchanged.

Only the failures of the sources of my chain are skipped: those signalled while one of my chain's cursors fetches from its source (`opening:` and `openingCursor:` sources, also the inner sequences of a `flatCollect:`), not the errors of the blocks of the stages, and not those of a pipeline that a block of a stage runs. My push path reads my source through its cursors, so that the failure is handled where the source is read and the read is retried there.
"
Class {
	#name : 'LazySkipFailed',
	#superclass : 'LazyStage',
	#instVars : [
		'exceptions',
		'block'
	],
	#category : 'Lazy-Stages',
	#package : 'Lazy',
	#tag : 'Stages'
}

{ #category : 'private' }
LazySkipFailed >> newCursorEnd: anObject [

	^ LazySkipFailedCursor new
		  setSource: (source newCursorEnd: anObject)
		  exceptions: exceptions
		  block: block
]

{ #category : 'printing' }
LazySkipFailed >> printStageOn: aStream [

	aStream
		nextPutAll: 'skipFailed: ';
		print: exceptions.
	block ifNotNil: [
		aStream nextPutAll: ' do: '.
		self printBlockOn: aStream ]
]

{ #category : 'initialization' }
LazySkipFailed >> setSource: aSequence exceptions: anExceptionSelector block: aBlockOrNil [

	source := aSequence.
	exceptions := anExceptionSelector.
	block := aBlockOrNil
]
