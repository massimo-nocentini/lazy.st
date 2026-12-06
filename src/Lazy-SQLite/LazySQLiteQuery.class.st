"
I am the source of `aSQLiteConnection lazyQuery: sql` (`lazyQuery:with:`) and of `aSQLiteStatement lazyRowsWith: values`: the rows (`SQLiteRow`s) of the statement, read through the `SQLiteCursor` that each terminal opens and closes (the batch source protocol: `nextBatch`, `close`). I am re-iterable: each terminal runs the statement again, so it sees the rows as they are then.

- `lazyQuery:` takes a statement from the connection's cache for each cursor, so the sequence can be iterated inside its own iteration (two cursors, two statements; the connection's Mutex is re-entrant for its owner).
- `lazyRowsWith:` reads a prepared statement, which has one cursor at a time: a terminal that opens it while its cursor is open (an iteration inside the iteration, or another process) signals `LazyCursorInUse`.

The values are copied when the sequence is made. The rows come a batch at a time: the cursor's first call of the plugin fetches the connection's `firstBatchRows` rows (16 by default), each later call twice as many, up to its `rowsPerBatch` (256 by default): 16, 32, 64, 128, then 256 rows (with a sqlite.st older than `SQLiteLimits>>firstBatchRows`, `rowsPerBatch` from the start). SQL functions, collations and the authorizer run up to a batch ahead of the consumer: up to 16, 32, 64 or 128 rows for the first batches, then up to 256. An early stop (`take:`, `detect:`, `first:`...) closes the cursor at once: its statement goes back to the cache, and the read transaction ends, so that another connection can commit. A failure after rows (an error at a row, a timeout) is signalled after the rows before it, at the pull that reaches it; the cursor cannot skip it (`canSkipFailed` is false). After an image restart a cursor that was open fails with `SQLiteClosed`, and the sequence, which holds no handle, can be iterated again once the connection is reopened.
"
Class {
	#name : 'LazySQLiteQuery',
	#superclass : 'LazyOpeningSource',
	#instVars : [
		'connection',
		'statement',
		'sql',
		'values'
	],
	#category : 'Lazy-SQLite',
	#package : 'Lazy-SQLite'
}

{ #category : 'instance creation' }
LazySQLiteQuery class >> on: aConnection sql: aString values: aCollection [

	^ self new setConnection: aConnection statement: nil sql: aString values: aCollection
]

{ #category : 'instance creation' }
LazySQLiteQuery class >> onStatement: aStatement values: aCollection [

	^ self new setConnection: nil statement: aStatement sql: nil values: aCollection
]

{ #category : 'private' }
LazySQLiteQuery >> openCursor [
	"A new SQLiteCursor on the rows. For a prepared statement, the checks and the opening hold the connection's Mutex (re-entrant), so that two processes cannot both pass the check; a statement that is closed or of a previous session of the image signals SQLiteClosed (cursorWith:), not LazyCursorInUse"

	statement ifNil: [ ^ connection query: sql with: values ].
	^ statement connection critical: [
		  (statement isClosed or: [ statement isOfThisSession not ]) ifFalse: [
			  statement hasCursor ifTrue: [
				  ^ LazyCursorInUse new signal: 'the statement ' , (statement sql printStringLimitedTo: 60)
					    , ' has an open cursor: a prepared statement has one at a time (lazyQuery: takes a statement of the cache for each cursor)' ] ].
		  statement cursorWith: values ]
]

{ #category : 'printing' }
LazySQLiteQuery >> printRecipeOn: aStream [

	statement
		ifNil: [
			aStream
				nextPutAll: 'aSQLiteConnection lazyQuery: ';
				nextPutAll: (sql printStringLimitedTo: 60) ]
		ifNotNil: [
			aStream
				nextPutAll: 'aSQLiteStatement(';
				nextPutAll: (statement sql printStringLimitedTo: 60);
				nextPutAll: ') lazyRowsWith: ';
				nextPutAll: (values printStringLimitedTo: 40).
			^ self ].
	values isEmpty ifFalse: [
		aStream
			nextPutAll: ' with: ';
			nextPutAll: (values printStringLimitedTo: 40) ]
]

{ #category : 'initialization' }
LazySQLiteQuery >> setConnection: aConnection statement: aStatement sql: aString values: aCollection [

	connection := aConnection.
	statement := aStatement.
	sql := aString ifNotNil: [ aString copy ].
	values := aCollection copy.
	self setBlock: [ self openCursor ] kind: #batch
]
