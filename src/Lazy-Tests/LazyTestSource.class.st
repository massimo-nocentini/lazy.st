"
I am a source for the tests: the elements of an Array, read through a cursor of my own, with a log of what happens (`name -> #open`, `name -> element`, `name -> #end`, `name -> #close`) and counts: opens, releases (closes that released the cursor: each cursor releases once) and reads after a release. My close can signal an error (`closeError:`), as a native source's could.
"
Class {
	#name : 'LazyTestSource',
	#superclass : 'LazySequence',
	#instVars : [
		'name',
		'elements',
		'log',
		'opens',
		'releases',
		'closeCalls',
		'readsAfterClose',
		'closeError'
	],
	#category : 'Lazy-Tests',
	#package : 'Lazy-Tests'
}

{ #category : 'instance creation' }
LazyTestSource class >> named: aString on: anArray log: aLog [

	^ self new setName: aString elements: anArray log: aLog
]

{ #category : 'instance creation' }
LazyTestSource class >> on: anArray [

	^ self named: 'src' on: anArray log: OrderedCollection new
]

{ #category : 'accessing' }
LazyTestSource >> closeCalls [

	^ closeCalls
]

{ #category : 'accessing' }
LazyTestSource >> closeError: anErrorClass [

	closeError := anErrorClass
]

{ #category : 'accessing' }
LazyTestSource >> elements [

	^ elements
]

{ #category : 'testing' }
LazyTestSource >> isReleased [
	"Whether every cursor opened on me was released"

	^ opens > 0 and: [ releases = opens ]
]

{ #category : 'accessing' }
LazyTestSource >> log [

	^ log
]

{ #category : 'private' }
LazyTestSource >> newCursorEnd: anObject [

	opens := opens + 1.
	log add: name -> #open.
	^ LazyTestSourceCursor new setOwner: self end: anObject
]

{ #category : 'private' }
LazyTestSource >> noteClose [

	releases := releases + 1.
	log add: name -> #close.
	closeError ifNotNil: [ :class | class new signal: 'close failed' ]
]

{ #category : 'private' }
LazyTestSource >> noteCloseCall [

	closeCalls := closeCalls + 1
]

{ #category : 'private' }
LazyTestSource >> noteEnd [

	log add: name -> #end
]

{ #category : 'private' }
LazyTestSource >> noteNext: anObject [

	log add: name -> anObject.
	^ anObject
]

{ #category : 'private' }
LazyTestSource >> noteReadAfterClose [

	readsAfterClose := readsAfterClose + 1
]

{ #category : 'accessing' }
LazyTestSource >> opens [

	^ opens
]

{ #category : 'printing' }
LazyTestSource >> printRecipeOn: aStream [

	aStream
		nextPutAll: 'LazyTestSource ';
		nextPutAll: name
]

{ #category : 'accessing' }
LazyTestSource >> readsAfterClose [

	^ readsAfterClose
]

{ #category : 'accessing' }
LazyTestSource >> releases [

	^ releases
]

{ #category : 'initialization' }
LazyTestSource >> setName: aString elements: anArray log: aLog [

	name := aString.
	elements := anArray.
	log := aLog.
	opens := 0.
	releases := 0.
	closeCalls := 0.
	readsAfterClose := 0
]
