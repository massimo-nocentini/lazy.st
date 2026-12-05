"
I am a stage of a lazy sequence: a recipe over my source (another LazySequence). Each subclass implements the push path (`pushInto:`, over the source's `pushInto:`) and the pull path (`newCursorEnd:`, a cursor over the source's cursor), with the same elements and the same order of side effects.
"
Class {
	#name : 'LazyStage',
	#superclass : 'LazySequence',
	#instVars : [
		'source'
	],
	#category : 'Lazy-Stages',
	#package : 'Lazy',
	#tag : 'Stages'
}

{ #category : 'printing' }
LazyStage >> printBlockOn: aStream [

	aStream nextPutAll: '[...]'
]

{ #category : 'printing' }
LazyStage >> printRecipeOn: aStream [

	source printRecipeOn: aStream.
	aStream space.
	self printStageOn: aStream
]

{ #category : 'printing' }
LazyStage >> printStageOn: aStream [

	self subclassResponsibility
]

{ #category : 'accessing' }
LazyStage >> source [

	^ source
]
