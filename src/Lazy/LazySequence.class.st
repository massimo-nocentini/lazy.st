"
I am a lazy sequence: a recipe of a source and stages that computes its elements only when a terminal asks for them.

	((1 to: 1000000) lazy select: [ :x | x isPrime ]) first: 10
	(LazySequence from: 1) collect: [ :x | x * x ]
	aReadStream lazy

Sources (`aCollection lazy`, `aStream lazy`, `anInteger lazyFrom`, and my class side: `on:`, `fromStream:`, `generate:`, `iterate:from:`, `from:`, `from:by:`, `repeat:`, `repeat:times:`, `opening:`, `openingCursor:`, `fromBatchSource:`, `fromCursor:`, `empty`, `concat:`). Stages, each answering a new sequence and leaving me unchanged: `collect:`, `select:`, `reject:`, `take:`, `takeWhile:`, `drop:`, `dropWhile:`, `flatCollect:`, `withIndexCollect:`, `zip:`, `zip:with:`, `,`, `chunked:`, `tap:`, `skipFailed:`, `skipFailed:do:`. Terminals: `do:`, `asArray`, `asOrderedCollection`, `as:`, `inject:into:`, `detect:`, `detect:ifNone:`, `anySatisfy:`, `allSatisfy:`, `noneSatisfy:`, `first`, `first:`, `ifEmpty:`, `isEmpty`, `notEmpty`, `count`, `count:`, `sum`, `sum:`, `max`, `min`, `includes:`, and `cursor` (a `LazyCursor`, for `next` one element at a time).

How I run:

- I am a recipe: immutable, and I hold no resource. Each terminal opens a fresh chain of cursors, runs it and closes it before it answers, also when a block signals an error, when a block returns from its method (`^`), and when the process is terminated (the unwind blocks close it). A recipe can be iterated again (each iteration computes again; a source that reads changing data may answer other elements), except a once-only source (below). `printOn:` prints the recipe and never iterates: an inspector or a debugger runs nothing.
- Each stage evaluates its block once per element that reaches it, in the order of the elements, when that element is computed: `((1 to: 3) lazy collect: f) select: p` evaluates f 1, p, f 2, p, f 3, p (an eager pipeline evaluates every f first). Two exceptions: `LazyCursor>>atEnd` and `LazyCursor>>peek` compute the next element ahead of `next`, and a source that reads native batches (SQLite, SimdCSV, PCRE2: their `Lazy-` packages) computes a whole batch in C first, so any image code that the producer calls while it computes the batch (SQL functions, collations, the authorizer, PCRE2 callouts) runs at fetch time, up to one batch ahead of the consumer.
- The terminals stop as early as they can: `take:`, `takeWhile:`, `detect:`, `detect:ifNone:`, `first`, `first:`, `anySatisfy:`, `allSatisfy:`, `noneSatisfy:`, `includes:`, `isEmpty` close the source as soon as they have their answer (`take:` closes its source before it hands the last element downstream); `take: 0` never opens its source.
- An infinite source (`from:`, `iterate:from:`, `repeat:`, a `generate:` that never ends) never ends under `asArray`, `count`, `sum`, `inject:into:`, `do:`: there is no hidden limit; put `take:` or `takeWhile:` before them.
- `nil` can be an element. `LazyCursor>>next` answers nil at the end, as a ReadStream does; `nextIfEnd:` tells the end from a nil element.
- I have no `size`: `count` says that it iterates.
- `first` and `max`/`min`/`sum` of an empty sequence signal `CollectionIsEmpty`, `detect:` without a match `NotFound`; `first: n` answers at most n elements (an Array), `sum:` of an empty sequence 0, as Collection's does.

Once-only sources. A source that wraps an object that already exists and is consumed by reading (`aStream lazy`, `LazySequence fromStream:`, `fromBatchSource:`, `fromCursor:`, and the native cursors of the `Lazy-` packages: `aSQLiteCursor lazy`, `aSimdCSVReader lazy`, `aWebFetchBodyStream lazyChunks` and `lazyLines`, which never make their request again) can be opened once: a second terminal signals `LazyAlreadyConsumed`, which names the terminal that consumed it. A probing terminal consumes it too: after `seq isEmpty`, `seq do: [ ... ]` signals. Probe and read with one cursor instead:

	| c |
	c := seq cursor.
	c atEnd ifFalse: [ c do: [ :each | ... ] ]

Native sources. `LazySequence opening: aBlock` reads the batch source that aBlock answers at each terminal (`nextBatch`, nil at the end, and `close`: see `LazyOpeningSource`); the `Lazy-` packages of the producers (SQLite, SimdCSV, PCRE2, WebFetch) are built on it. `openingCursor: aBlock` reads an object with `next` (nil at the end) and `close`. Batch sizes are the producer's (`LazyGrowth` is a policy that a producer may copy). An asynchronous producer waits inside its `nextBatch` (WebFetch on the semaphore of its call, which the host signals): the process sleeps and the others run; the library has no waiting state and never polls. Such a pipeline in the UI process freezes the UI as a blocking read does: fork it.

Errors. An error in a block is signalled in that block, inside the terminal, and a handler around the terminal sees it; the chain is closed when the stack unwinds. A failure of a native source is signalled by its `nextBatch` after the elements before it, at the pull that reaches the failed element; `skipFailed: exceptions do: aBlock` skips such failures when the source can (`canSkipFailed`, as SimdCSV's reader), never the errors of the stages' blocks. An error of a source's `close` is ignored while the chain unwinds because of another error, on an early stop (`take:`, `takeWhile:`, the sequence of a `zip:` that had not ended when the other one did, and the terminals that stop early), on a non-local return and on `Process>>terminate`, by pull as by push; it is signalled after a normal end and by `LazyCursor>>close`. The errors of the library itself: `LazyAlreadyConsumed`, `LazyCursorInUse`, and `LazyError` for a misuse (`take: -1`, `chunked: 0`).

Processes. A recipe can be iterated by several processes at once, each with its own cursors; a `LazyCursor` belongs to one process at a time.

To write a source of your own, subclass me and implement `newCursorEnd:` (a `LazyStageCursor` whose `basicNext` answers an element or the end object it was given, and whose `close` releases what it opened) and `printRecipeOn:`; `pushInto:` (the push path of the terminals) then runs over that cursor, and a faster one can override it.
"
Class {
	#name : 'LazySequence',
	#superclass : 'Object',
	#category : 'Lazy-Sequences',
	#package : 'Lazy',
	#tag : 'Sequences'
}

{ #category : 'private' }
LazySequence class >> isErrorSelector: anObject [
	"Whether anObject is an Error class, or an ExceptionSet (with exclusions or not) of Error classes and such sets that leaves one at least: what skipFailed: accepts. A Warning or a Notification is no failure of a source (the sources catch Errors only), so skipFailed: refuses it at once rather than let it pass unskipped; and an ExceptionSet that names no Error class, or excludes all it names (Error - Error), which would skip nothing"

	^ (self errorClassesIn: anObject) ifNil: [ false ] ifNotNil: [ :classes | classes notEmpty ]
]

{ #category : 'private' }
LazySequence class >> errorClassesIn: anObject [
	"The Error classes that anObject names (an Error class, or an ExceptionSet of them and of such sets) and does not exclude whole; nil when it is or holds anything else, or excludes what is no exception"

	| classes exclusions |
	anObject isBehavior ifTrue: [
		^ (anObject includesBehavior: Error)
			  ifTrue: [ { anObject } ]
			  ifFalse: [ nil ] ].
	(anObject isKindOf: ExceptionSet) ifFalse: [ ^ nil ].
	classes := OrderedCollection new.
	(anObject instVarNamed: #exceptions) do: [ :each | (self errorClassesIn: each) ifNil: [ ^ nil ] ifNotNil: [ :found | classes addAll: found ] ].
	(anObject class allInstVarNames includes: #exclusions) ifFalse: [ ^ classes ].
	exclusions := anObject instVarNamed: #exclusions.
	(exclusions allSatisfy: [ :each | self isExceptionSelector: each ]) ifFalse: [ ^ nil ].
	^ classes reject: [ :each | exclusions anySatisfy: [ :exclusion | self does: exclusion exclude: each ] ]
]

{ #category : 'private' }
LazySequence class >> isExceptionSelector: anObject [
	"Whether anObject is an Exception class, or an ExceptionSet of them and of such sets, with exclusions or not"

	anObject isBehavior ifTrue: [ ^ anObject includesBehavior: Exception ].
	(anObject isKindOf: ExceptionSet) ifFalse: [ ^ false ].
	((anObject instVarNamed: #exceptions) allSatisfy: [ :each | self isExceptionSelector: each ]) ifFalse: [ ^ false ].
	^ (anObject class allInstVarNames includes: #exclusions) not or: [
		  (anObject instVarNamed: #exclusions) allSatisfy: [ :each | self isExceptionSelector: each ] ]
]

{ #category : 'private' }
LazySequence class >> does: anExclusion exclude: anErrorClass [
	"Does anExclusion take every exception of anErrorClass away? An ExceptionSet with exclusions of its own is taken to exclude nothing whole (so that a selector that skips something is never refused)"

	anExclusion isBehavior ifTrue: [ ^ anErrorClass includesBehavior: anExclusion ].
	(anExclusion class allInstVarNames includes: #exclusions) ifTrue: [ ^ false ].
	^ (anExclusion instVarNamed: #exceptions) anySatisfy: [ :each | self does: each exclude: anErrorClass ]
]

{ #category : 'sources' }
LazySequence class >> concat: aCollectionOfSequences [
	"The elements of each sequence (or collection) of aCollectionOfSequences, one after the other; each is opened when it is reached"

	^ LazyConcatenation new setSequences: (aCollectionOfSequences asArray collect: [ :each | each lazy ])
]

{ #category : 'sources' }
LazySequence class >> empty [
	"A sequence without elements"

	^ self on: #(  )
]

{ #category : 'sources' }
LazySequence class >> from: anInteger [
	"anInteger, anInteger + 1, ...: infinite"

	^ self from: anInteger by: 1
]

{ #category : 'sources' }
LazySequence class >> from: aNumber by: aStep [
	"aNumber, aNumber + aStep, aNumber + aStep + aStep, ...: infinite"

	^ LazyIterateSource new setSeed: aNumber step: aStep
]

{ #category : 'sources' }
LazySequence class >> fromBatchSource: aBatchSource [
	"The elements of aBatchSource, a batch source that exists already (as for opening:: nextBatch, close, optionally canSkipFailed and skipFailed), from where it is: a once-only source, which the first terminal reads and closes"

	^ LazyOnceOnlySource new setSource: aBatchSource kind: #batch
]

{ #category : 'sources' }
LazySequence class >> fromCursor: anObject [
	"The values of next of anObject, an object that exists already (as for openingCursor:: next, nil at the end, and close), from where it is: a once-only source, which the first terminal reads and closes"

	^ LazyOnceOnlySource new setSource: anObject kind: #cursor
]

{ #category : 'sources' }
LazySequence class >> fromStream: aStream [
	"The elements that aStream answers to next until it is atEnd: a once-only source, read as the stream is when a terminal opens it"

	^ LazyStreamSource new setStream: aStream
]

{ #category : 'sources' }
LazySequence class >> generate: aBlock [
	"The values of aBlock value: end, until it answers end (an object of its own for each iteration); re-iterable when aBlock computes from nothing it changes"

	^ LazyGenerateSource new setBlock: aBlock
]

{ #category : 'sources' }
LazySequence class >> iterate: aBlock from: anObject [
	"anObject, (aBlock value: anObject), (aBlock value: (aBlock value: anObject)), ...: infinite; aBlock runs when the next element is asked for"

	^ LazyIterateSource new setSeed: anObject block: aBlock
]

{ #category : 'sources' }
LazySequence class >> on: aCollection [
	"The elements of aCollection, in the order of its do:, read at each step (no copy; a non-sequenceable collection is copied into an Array when a cursor opens on it)"

	^ LazyCollectionSource new setCollection: aCollection
]

{ #category : 'sources' }
LazySequence class >> opening: aBlock [
	"The elements of the batch source that aBlock answers, evaluated anew by each terminal (re-iterable). A batch source understands nextBatch (a non-empty sequenceable collection of the next elements, or nil at the end; a failure of the source is signalled at the call that would answer the failed element, after the elements before it) and close (idempotent), and optionally canSkipFailed and skipFailed (see skipFailed:do:)"

	^ LazyOpeningSource new setBlock: aBlock kind: #batch
]

{ #category : 'sources' }
LazySequence class >> openingCursor: aBlock [
	"The values of next of the object that aBlock answers, evaluated anew by each terminal (re-iterable), until next answers nil (nil cannot be an element); the object understands close, and optionally canSkipFailed and skipFailed"

	^ LazyOpeningSource new setBlock: aBlock kind: #cursor
]

{ #category : 'sources' }
LazySequence class >> repeat: anObject [
	"anObject, anObject, ...: infinite"

	^ LazyRepeatSource new setObject: anObject times: nil
]

{ #category : 'sources' }
LazySequence class >> repeat: anObject times: anInteger [
	"anObject, anInteger times"

	(anInteger isInteger and: [ anInteger >= 0 ]) ifFalse: [
		^ LazyError signal: 'repeat:times: needs an integer >= 0, not ' , anInteger printString ].
	^ LazyRepeatSource new setObject: anObject times: anInteger
]

{ #category : 'private' }
LazySequence class >> terminalSelectors [
	"The terminals that open a chain, whose names LazyAlreadyConsumed reports"

	^ #( #do: #asArray #asOrderedCollection #as: #inject:into: #detect: #detect:ifNone: #anySatisfy: #allSatisfy: #noneSatisfy: #first #first: #ifEmpty: #isEmpty #notEmpty #count #count: #sum #sum: #max #min #includes: #cursor )
]

{ #category : 'stages' }
LazySequence >> , aSequenceOrCollection [
	"My elements, then those of aSequenceOrCollection"

	^ LazyConcatenation new setSequences: { self. aSequenceOrCollection lazy }
]

{ #category : 'terminals' }
LazySequence >> allSatisfy: aBlock [
	"Whether aBlock answers true for every element; stops at the first false"

	self pushInto: [ :each | (aBlock value: each) ifFalse: [ ^ false ] ].
	^ true
]

{ #category : 'terminals' }
LazySequence >> anySatisfy: aBlock [
	"Whether aBlock answers true for an element; stops at the first true"

	self pushInto: [ :each | (aBlock value: each) ifTrue: [ ^ true ] ].
	^ false
]

{ #category : 'terminals' }
LazySequence >> as: aCollectionClass [
	"A new instance of aCollectionClass with all my elements (aCollectionClass withAll:)"

	^ aCollectionClass withAll: self asOrderedCollection
]

{ #category : 'terminals' }
LazySequence >> asArray [
	"An Array of all my elements"

	| stream |
	stream := WriteStream on: (Array new: 16).
	self pushInto: [ :each | stream nextPut: each ].
	^ stream contents
]

{ #category : 'terminals' }
LazySequence >> asOrderedCollection [
	"An OrderedCollection of all my elements"

	| elements |
	elements := OrderedCollection new.
	self pushInto: [ :each | elements addLast: each ].
	^ elements
]

{ #category : 'stages' }
LazySequence >> chunked: anInteger [
	"Arrays of anInteger consecutive elements; the last one has the rest (fewer, never empty)"

	(anInteger isInteger and: [ anInteger > 0 ]) ifFalse: [
		^ LazyError signal: 'chunked: needs an integer > 0, not ' , anInteger printString ].
	^ LazyChunked new setSource: self size: anInteger
]

{ #category : 'stages' }
LazySequence >> collect: aBlock [
	"The values of aBlock for my elements"

	^ LazyCollect new setSource: self block: aBlock
]

{ #category : 'terminals' }
LazySequence >> count [
	"The number of my elements (iterates them all)"

	| count |
	count := 0.
	self pushInto: [ :each | count := count + 1 ].
	^ count
]

{ #category : 'terminals' }
LazySequence >> count: aBlock [
	"The number of my elements for which aBlock answers true"

	| count |
	count := 0.
	self pushInto: [ :each | (aBlock value: each) ifTrue: [ count := count + 1 ] ].
	^ count
]

{ #category : 'terminals' }
LazySequence >> cursor [
	"A LazyCursor on a fresh chain: next, nextIfEnd:, atEnd, peek, next:, do:, upToEnd, close. The caller closes it, or reads it to its end"

	^ LazyCursor on: self
]

{ #category : 'terminals' }
LazySequence >> detect: aBlock [
	"The first element for which aBlock answers true; NotFound when there is none"

	^ self detect: aBlock ifNone: [ NotFound signalFor: aBlock in: self ]
]

{ #category : 'terminals' }
LazySequence >> detect: aBlock ifNone: exceptionBlock [
	"The first element for which aBlock answers true, or the value of exceptionBlock"

	self pushInto: [ :each | (aBlock value: each) ifTrue: [ ^ each ] ].
	^ exceptionBlock value
]

{ #category : 'terminals' }
LazySequence >> do: aBlock [
	"Evaluate aBlock with each element"

	self pushInto: aBlock
]

{ #category : 'stages' }
LazySequence >> drop: anInteger [
	"My elements after the first anInteger"

	(anInteger isInteger and: [ anInteger >= 0 ]) ifFalse: [
		^ LazyError signal: 'drop: needs an integer >= 0, not ' , anInteger printString ].
	^ LazyDrop new setSource: self count: anInteger
]

{ #category : 'stages' }
LazySequence >> dropWhile: aBlock [
	"My elements from the first one for which aBlock answers false"

	^ LazyDropWhile new setSource: self block: aBlock
]

{ #category : 'terminals' }
LazySequence >> first [
	"My first element; CollectionIsEmpty when I have none"

	self pushInto: [ :each | ^ each ].
	^ CollectionIsEmpty signalWith: self
]

{ #category : 'terminals' }
LazySequence >> first: anInteger [
	"An Array of my first anInteger elements (fewer when I have fewer)"

	| stream |
	stream := WriteStream on: (Array new: 16).
	(self take: anInteger) pushInto: [ :each | stream nextPut: each ].
	^ stream contents
]

{ #category : 'stages' }
LazySequence >> flatCollect: aBlock [
	"The elements of the collections or sequences that aBlock answers for my elements; each one is opened when it is reached and closed when it is exhausted or when the chain closes"

	^ LazyFlatCollect new setSource: self block: aBlock
]

{ #category : 'terminals' }
LazySequence >> ifEmpty: aBlock [
	"The value of aBlock when I have no element, else myself (probing consumes a once-only source)"

	^ self isEmpty
		  ifTrue: [ aBlock value ]
		  ifFalse: [ self ]
]

{ #category : 'terminals' }
LazySequence >> includes: anObject [
	"Whether an element is = to anObject; stops at the first one"

	self pushInto: [ :each | each = anObject ifTrue: [ ^ true ] ].
	^ false
]

{ #category : 'terminals' }
LazySequence >> inject: anObject into: aBlock [
	"Accumulate: aBlock value: (the result so far) value: each element, from anObject"

	| result |
	result := anObject.
	self pushInto: [ :each | result := aBlock value: result value: each ].
	^ result
]

{ #category : 'terminals' }
LazySequence >> isEmpty [
	"Whether I have no element (opens the source; consumes a once-only one)"

	self pushInto: [ :each | ^ false ].
	^ true
]

{ #category : 'converting' }
LazySequence >> lazy [
	"Myself"

	^ self
]

{ #category : 'terminals' }
LazySequence >> max [
	"My largest element (max:); CollectionIsEmpty when I have none"

	| result any |
	any := false.
	self pushInto: [ :each |
		any
			ifTrue: [ result := result max: each ]
			ifFalse: [
				any := true.
				result := each ] ].
	any ifFalse: [ ^ CollectionIsEmpty signalWith: self ].
	^ result
]

{ #category : 'terminals' }
LazySequence >> min [
	"My smallest element (min:); CollectionIsEmpty when I have none"

	| result any |
	any := false.
	self pushInto: [ :each |
		any
			ifTrue: [ result := result min: each ]
			ifFalse: [
				any := true.
				result := each ] ].
	any ifFalse: [ ^ CollectionIsEmpty signalWith: self ].
	^ result
]

{ #category : 'private' }
LazySequence >> newCursorEnd: anObject [
	"Open a fresh chain: a LazyStageCursor whose basicNext answers my next element, or anObject at the end"

	^ self subclassResponsibility
]

{ #category : 'terminals' }
LazySequence >> noneSatisfy: aBlock [
	"Whether aBlock answers false for every element; stops at the first true"

	self pushInto: [ :each | (aBlock value: each) ifTrue: [ ^ false ] ].
	^ true
]

{ #category : 'terminals' }
LazySequence >> notEmpty [
	"Whether I have an element (opens the source; consumes a once-only one)"

	^ self isEmpty not
]

{ #category : 'printing' }
LazySequence >> printOn: aStream [
	"The recipe, without iterating"

	aStream nextPutAll: 'a LazySequence ('.
	self printRecipeOn: aStream.
	aStream nextPut: $)
]

{ #category : 'printing' }
LazySequence >> printRecipeOn: aStream [
	"Print how I am made, without iterating"

	self subclassResponsibility
]

{ #category : 'private' }
LazySequence >> pushCursor: aCursor into: aBlock [
	"Evaluate aBlock with each element of aCursor, then close it; when the stack unwinds (an error, an early exit, a terminate), close it ignoring the errors of its close"

	| end each |
	end := aCursor end.
	[ [ (each := aCursor basicNext) == end ] whileFalse: [ aBlock value: each ] ]
		ifCurtailed: [ aCursor closeQuietly ].
	aCursor close
]

{ #category : 'private' }
LazySequence >> pushInto: aBlock [
	"Evaluate aBlock with each element, opening what I need and closing it before I answer, also when the stack unwinds (the push path of the terminals)"

	self pushCursor: (self newCursorEnd: Object new) into: aBlock
]

{ #category : 'stages' }
LazySequence >> reject: aBlock [
	"My elements for which aBlock answers false"

	^ LazySelect new setSource: self block: aBlock rejecting: true
]

{ #category : 'stages' }
LazySequence >> select: aBlock [
	"My elements for which aBlock answers true"

	^ LazySelect new setSource: self block: aBlock rejecting: false
]

{ #category : 'stages' }
LazySequence >> skipFailed: anExceptionSelector [
	"My elements, where a failure that anExceptionSelector handles, of a native source of my chain that can skip it (canSkipFailed), is skipped: the source passes the failed element and the reading goes on"

	^ self skipFailed: anExceptionSelector do: nil
]

{ #category : 'stages' }
LazySequence >> skipFailed: anExceptionSelector do: aBlock [
	"My elements, where a failure that anExceptionSelector (an Error class or an ExceptionSet of Error classes: the sources signal their failures as Errors, and catch only those) handles, of a native source of my chain that can skip it (canSkipFailed), is skipped: aBlock is evaluated with the error (cull:), then the source passes the failed element (skipFailed) and the reading goes on. A source that cannot skip lets the error pass; the errors of the blocks of the stages are never skipped"

	(self class isErrorSelector: anExceptionSelector) ifFalse: [
		^ LazyError signal: 'skipFailed: needs an Error class or an ExceptionSet of them, not ' , anExceptionSelector printString ].
	^ LazySkipFailed new setSource: self exceptions: anExceptionSelector block: aBlock
]

{ #category : 'terminals' }
LazySequence >> sum [
	"The sum of my elements (from the first one, so that it works with any +); CollectionIsEmpty when I have none"

	| result any |
	any := false.
	self pushInto: [ :each |
		any
			ifTrue: [ result := result + each ]
			ifFalse: [
				any := true.
				result := each ] ].
	any ifFalse: [ ^ CollectionIsEmpty signalWith: self ].
	^ result
]

{ #category : 'terminals' }
LazySequence >> sum: aBlock [
	"The sum of the values of aBlock for my elements (from the first value); 0 when I have none"

	| result any |
	any := false.
	self pushInto: [ :each |
		any
			ifTrue: [ result := result + (aBlock value: each) ]
			ifFalse: [
				any := true.
				result := aBlock value: each ] ].
	^ any
		  ifTrue: [ result ]
		  ifFalse: [ 0 ]
]

{ #category : 'stages' }
LazySequence >> take: anInteger [
	"My first anInteger elements; the source is closed as soon as the last one is computed, and never opened for 0"

	(anInteger isInteger and: [ anInteger >= 0 ]) ifFalse: [
		^ LazyError signal: 'take: needs an integer >= 0, not ' , anInteger printString ].
	^ LazyTake new setSource: self count: anInteger
]

{ #category : 'stages' }
LazySequence >> takeWhile: aBlock [
	"My elements up to the first one for which aBlock answers false (excluded); the source is closed then"

	^ LazyTakeWhile new setSource: self block: aBlock
]

{ #category : 'stages' }
LazySequence >> tap: aBlock [
	"My elements, unchanged; aBlock is evaluated with each one as it passes"

	^ LazyTap new setSource: self block: aBlock
]

{ #category : 'stages' }
LazySequence >> withIndexCollect: aBlock [
	"The values of aBlock value: each value: its index (from 1)"

	^ LazyWithIndexCollect new setSource: self block: aBlock
]

{ #category : 'stages' }
LazySequence >> zip: aSequenceOrCollection [
	"Arrays of two elements, mine and the one of aSequenceOrCollection at the same place; ends with the shorter"

	^ LazyZip new setSource: self other: aSequenceOrCollection lazy block: nil
]

{ #category : 'stages' }
LazySequence >> zip: aSequenceOrCollection with: aBlock [
	"The values of aBlock value: mine value: the element of aSequenceOrCollection at the same place; ends with the shorter"

	^ LazyZip new setSource: self other: aSequenceOrCollection lazy block: aBlock
]
