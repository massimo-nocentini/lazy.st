"
I am the cursor of a skipFailed: stage: I answer my source's elements unchanged. The cursors that read a native source look for me in the stack when their source fails (`LazyStageCursor>>skipFailure:above:`): I am found only through the cursors of my chain.
"
Class {
	#name : 'LazySkipFailedCursor',
	#superclass : 'LazyStageCursor',
	#instVars : [
		'exceptions',
		'block'
	],
	#category : 'Lazy-Cursors',
	#package : 'Lazy',
	#tag : 'Cursors'
}

{ #category : 'reading' }
LazySkipFailedCursor >> basicNext [

	^ source basicNext
]

{ #category : 'testing' }
LazySkipFailedCursor >> handles: anError [
	"Whether I skip anError"

	^ exceptions handles: anError
]

{ #category : 'private' }
LazySkipFailedCursor >> noteSkipped: anError [
	"Evaluate my block with anError, before the source passes the failed element"

	block ifNotNil: [ :action | action cull: anError ]
]

{ #category : 'initialization' }
LazySkipFailedCursor >> setSource: aCursor exceptions: anExceptionSelector block: aBlockOrNil [

	self setSource: aCursor.
	exceptions := anExceptionSelector.
	block := aBlockOrNil
]
