"
I check Lazy-SQLite: `lazyQuery:` re-runs its query at each terminal and copies its values; an early stop closes the cursor at once, so that another connection commits right after `take: 10` (where a cursor left open keeps it busy); a failure after rows comes after every row before it, at every batch size, by push and by pull, and leaves the connection usable; a prepared statement's sequence signals `LazyCursorInUse` when it is opened inside its own iteration, while `lazyQuery:` opens independent cursors; `aSQLiteCursor lazy` is once-only and reads from where the cursor is; printing runs nothing; two processes that open a prepared statement's sequence at once get one cursor and one `LazyCursorInUse` (never `SQLiteMisuse`), while `lazyQuery:` serves both; a closed statement, or one of a previous session of the image, signals `SQLiteClosed`; a cursor of a previous session closes without an error. Every test is skipped when the VM has no SQLitePlugin.
"
Class {
	#name : 'LazySQLiteTest',
	#superclass : 'TestCase',
	#instVars : [
		'connections',
		'directory'
	],
	#category : 'Lazy-SQLite-Tests',
	#package : 'Lazy-SQLite-Tests'
}

{ #category : 'accessing' }
LazySQLiteTest class >> defaultTimeLimit [

	^ 60 seconds
]

{ #category : 'helpers' }
LazySQLiteTest >> directory [

	^ directory ifNil: [ directory := (FileReference newTempFilePrefix: 'lazy-sqlite-' suffix: '') ensureCreateDirectory ]
]

{ #category : 'helpers' }
LazySQLiteTest >> errorQuery [
	"5000 rows, whose 1000th fails (an integer overflow in abs)"

	^ 'WITH RECURSIVE c(x) AS (SELECT 1 UNION ALL SELECT x + 1 FROM c WHERE x < 5000) SELECT x, CASE WHEN x = 1000 THEN abs(-9223372036854775807 - 1) ELSE x END FROM c'
]

{ #category : 'helpers' }
LazySQLiteTest >> fill: aConnection rows: anInteger [

	aConnection execute: 'CREATE TABLE t(x INTEGER)'.
	aConnection execute: 'INSERT INTO t WITH RECURSIVE c(x) AS (SELECT 1 UNION ALL SELECT x + 1 FROM c WHERE x < ' , anInteger printString , ') SELECT x FROM c'.
	^ aConnection
]

{ #category : 'helpers' }
LazySQLiteTest >> memory [

	^ self track: SQLite memory
]

{ #category : 'helpers' }
LazySQLiteTest >> open: aName [

	^ self track: (SQLite open: (self directory / aName) fullName)
]

{ #category : 'helpers' }
LazySQLiteTest >> rowsBeforeFailureOf: aBlock [
	"{ the rows that aBlock pushed into the block it is given before an SQLiteError. that error, or nil }"

	| count error |
	count := 0.
	error := [
	         aBlock value: [ :row | count := count + 1 ].
	         nil ]
		         on: SQLiteError
		         do: [ :e | e return: e ].
	^ {
		  count.
		  error }
]

{ #category : 'running' }
LazySQLiteTest >> setUp [

	super setUp.
	connections := OrderedCollection new.
	SQLite isAvailable ifFalse: [ self skip: 'SQLitePlugin not available' ]
]

{ #category : 'running' }
LazySQLiteTest >> tearDown [

	(SQLitePrimitives respondsTo: #clearTestHooks) ifTrue: [ SQLitePrimitives clearTestHooks ].
	connections ifNotNil: [
		connections reverseDo: [ :each |
			[ each close ]
				on: Error
				do: [ :error | error return: nil ] ].
		connections := nil ].
	directory ifNotNil: [
		[ directory deleteAll ]
			on: Error
			do: [ :error | error return: nil ].
		directory := nil ].
	super tearDown
]

{ #category : 'tests' }
LazySQLiteTest >> testCursorLazyIsOnceOnly [
	"aSQLiteCursor lazy reads from where the cursor is, closes it, and cannot be read again"

	| db cursor seq |
	db := self fill: self memory rows: 10.
	cursor := db query: 'SELECT x FROM t ORDER BY x'.
	self assert: (cursor next at: 1) equals: 1.
	seq := cursor lazy.
	self assert: (seq collect: [ :row | row at: 1 ]) asArray equals: (2 to: 10) asArray.
	self assert: cursor isClosed.
	self should: [ seq asArray ] raise: LazyAlreadyConsumed.
	cursor := db query: 'SELECT x FROM t ORDER BY x'.
	self assert: ((cursor lazy take: 2) collect: [ :row | row at: 1 ]) asArray equals: #( 1 2 ).
	self assert: cursor isClosed.
	"the statement went back to the cache: the connection reads on"
	self assert: ((db rowsOf: 'SELECT count(*) FROM t') first at: 1) equals: 10
]

{ #category : 'tests' }
LazySQLiteTest >> testEarlyStopLetsAWriterCommit [
	"After take: 10 (and the other early stops) the cursor is closed, so another connection's write commits at once; a cursor left open after 10 rows keeps the writer busy (natively, where files are locked)"

	| a b seq inserted cursor |
	a := self fill: (self open: 'early.db') rows: 10000.
	b := self open: 'early.db'.
	b busyTimeout: 0.
	seq := (a lazyQuery: 'SELECT x FROM t') collect: [ :row | row at: 1 ].
	inserted := 0.
	{
		[ (seq take: 10) asArray ].
		[ (seq take: 10) cursor upToEnd ].
		[ seq first: 10 ].
		[ seq detect: [ :x | x = 10 ] ].
		[ seq anySatisfy: [ :x | x = 10 ] ].
		[ (seq takeWhile: [ :x | x < 10 ]) asArray ].
		[ seq first ] } do: [ :terminal |
		terminal value.
		b execute: 'INSERT INTO t VALUES (0)'.
		inserted := inserted + 1 ].
	self assert: ((b rowsOf: 'SELECT count(*) FROM t WHERE x = 0') first at: 1) equals: inserted.
	SQLite host = #native ifTrue: [
		cursor := a query: 'SELECT x FROM t'.
		10 timesRepeat: [ cursor next ].
		self should: [ b execute: 'INSERT INTO t VALUES (0)' ] raise: SQLiteBusy.
		cursor close.
		b execute: 'INSERT INTO t VALUES (0)' ]
]

{ #category : 'tests' }
LazySQLiteTest >> testFailureAfterRows [
	"The error at row 1000 comes after the 999 rows before it, at every batch size, by push and by pull; the connection is usable after it"

	| db seq |
	db := self memory.
	#( 1 7 256 4096 ) do: [ :size |
		db limits: (db limits rowsPerBatch: size; yourself).
		seq := db lazyQuery: self errorQuery.
		{
			[ :each | seq do: each ].
			[ :each | (seq select: [ :row | true ]) inject: 0 into: [ :sum :row | each value: row. sum + 1 ] ].
			[ :each | seq cursor do: each ].
			[ :each |
			| cursor row |
			cursor := seq cursor.
			[ (row := cursor next) notNil ] whileTrue: [ each value: row ] ] } do: [ :reading |
			| result |
			result := self rowsBeforeFailureOf: reading.
			self assert: result first equals: 999.
			self assert: result second notNil.
			self assert: ((db rowsOf: 'SELECT 41 + 1') first at: 1) equals: 42 ] ]
]

{ #category : 'tests' }
LazySQLiteTest >> testLazyQueryIsReiterable [
	"Each terminal runs the query again and sees the rows as they are then; the values are copied when the sequence is made"

	| db seq values |
	db := self fill: self memory rows: 10.
	seq := (db lazyQuery: 'SELECT x FROM t ORDER BY x') collect: [ :row | row at: 1 ].
	self assert: seq asArray equals: (1 to: 10) asArray.
	db execute: 'INSERT INTO t VALUES (11)'.
	self assert: seq asArray equals: (1 to: 11) asArray.
	self assert: seq count equals: 11.
	values := Array with: 8.
	seq := (db lazyQuery: 'SELECT x FROM t WHERE x > ? ORDER BY x' with: values) collect: [ :row | row at: 1 ].
	values at: 1 put: 0.
	self assert: seq asArray equals: #( 9 10 11 ).
	self assert: (seq inject: 0 into: [ :a :x | a + x ]) equals: 30.
	"a sequence iterated inside its own iteration opens independent cursors"
	self assert: ((seq take: 2) collect: [ :x | seq count ]) asArray equals: #( 3 3 )
]

{ #category : 'tests' }
LazySQLiteTest >> testPrintingRunsNothing [

	| db seq |
	db := self memory.
	seq := (db lazyQuery: 'SELECT nonsense FROM nowhere' with: #( 1 )) take: 3.
	self assert: (seq printString includesSubstring: 'lazyQuery: ''SELECT nonsense FROM nowhere'' with: #(1)').
	self should: [ seq asArray ] raise: SQLiteError
]

{ #category : 'tests' }
LazySQLiteTest >> testStatementHasOneCursorAtATime [
	"lazyRowsWith: reads a prepared statement again at each terminal; opened inside its own iteration it signals LazyCursorInUse, and the outer cursor is closed by the unwind. (Two rows per batch: a cursor gives its statement back as soon as SQLite has answered the last row, so inside the last batch the statement is free again)"

	| db statement seq |
	db := self fill: self memory rows: 10.
	db limits: (db limits
			 rowsPerBatch: 2;
			 yourself).
	statement := db prepare: 'SELECT x FROM t WHERE x > ? ORDER BY x'.
	[
	seq := (statement lazyRowsWith: #( 5 )) collect: [ :row | row at: 1 ].
	self assert: seq asArray equals: #( 6 7 8 9 10 ).
	self assert: (seq first: 2) equals: #( 6 7 ).
	self deny: statement hasCursor.
	self should: [ seq do: [ :x | seq first ] ] raise: LazyCursorInUse.
	self deny: statement hasCursor.
	self assert: seq count equals: 5.
	self assert: ((statement lazyRowsWith: #( 8 )) collect: [ :row | row at: 1 ]) asArray equals: #( 9 10 ) ] ensure: [ statement release ]
]

{ #category : 'helpers' }
LazySQLiteTest >> restartUnder: aConnection [
	"As after a save and a restart of the image: a new session (sqlite.st's test hook), and the plugin knows none of the handles of before"

	SQLitePrimitives testHook: #session value: Object new.
	SQLitePrimitives primRelease: aConnection handle
]

{ #category : 'helpers' }
LazySQLiteTest >> twoProcessesRead: aSequence while: aConnection isHeld: aBlock [
	"Two processes iterate aSequence, which they open while a third process holds aConnection's Mutex (a query in progress), so that both wait to open it at once; each waits 50 ms after each element, so that both have opened or failed before either ends. Answer the errors (class names) and the rows read, for aBlock"

	| hold release done errors rows processes |
	hold := Semaphore new.
	release := Semaphore new.
	done := Semaphore new.
	errors := OrderedCollection new.
	rows := OrderedCollection new.
	processes := OrderedCollection new.
	processes add: [ aConnection critical: [ hold signal. release wait ] ] fork.
	hold wait.
	2 timesRepeat: [
		processes add: [
			[
			[ aSequence do: [ :row |
				rows add: row.
				(Delay forMilliseconds: 50) wait ] ]
				on: Error
				do: [ :error | errors add: error class name ] ] ensure: [ done signal ] ] fork ].
	(Delay forMilliseconds: 50) wait.
	release signal.
	"waitTimeoutSeconds: is in Pharo 12 to 15 (waitTimeoutMSecs: is deprecated in Pharo 15, whose automatic rewrite changed this method at each run)"
	2 timesRepeat: [ self deny: (done waitTimeoutSeconds: 10) ].
	processes do: [ :each | each isTerminated ifFalse: [ each terminate ] ].
	aBlock value: errors asArray value: rows asArray
]

{ #category : 'tests' }
LazySQLiteTest >> testTwoProcessesOpenAtOnce [
	"A prepared statement has one cursor: two processes that open its sequence at once get one cursor and one LazyCursorInUse, not SQLiteMisuse (the check and the opening hold the connection's Mutex); lazyQuery: takes a statement of the cache for each cursor and serves both"

	| db statement |
	"(two rows per batch: a cursor gives its statement back as soon as SQLite has answered the last row)"
	db := self fill: self memory rows: 1000.
	db limits: (db limits
			 rowsPerBatch: 2;
			 yourself).
	statement := db prepare: 'SELECT x FROM t WHERE x <= 3 OR x > 999 ORDER BY x'.
	[
	self
		twoProcessesRead: ((statement lazyRowsWith: #( )) collect: [ :row | row at: 1 ])
		while: db
		isHeld: [ :errors :rows |
			self assert: errors equals: #( #LazyCursorInUse ).
			self assert: rows equals: #( 1 2 3 1000 ) ].
	self deny: statement hasCursor.
	self
		twoProcessesRead: ((db lazyQuery: 'SELECT x FROM t WHERE x <= 3 ORDER BY x') collect: [ :row | row at: 1 ])
		while: db
		isHeld: [ :errors :rows |
			self assert: errors isEmpty.
			self assert: rows asSortedCollection asArray equals: #( 1 1 2 2 3 3 ) ] ] ensure: [ statement release ]
]

{ #category : 'tests' }
LazySQLiteTest >> testClosedStatementSignalsSQLiteClosed [
	"A prepared statement whose connection was closed, or that is of a previous session of the image, signals SQLiteClosed when its sequence opens, also when its cursor was open then (not LazyCursorInUse)"

	| db statement cursor |
	db := self fill: self memory rows: 300.
	statement := db prepare: 'SELECT x FROM t'.
	cursor := statement cursorWith: #( ).
	cursor next.
	db close.
	self should: [ (statement lazyRowsWith: #( )) asArray ] raise: SQLiteClosed.
	db := self fill: self memory rows: 300.
	statement := db prepare: 'SELECT x FROM t'.
	cursor := statement cursorWith: #( ).
	cursor next.
	self restartUnder: db.
	self should: [ (statement lazyRowsWith: #( )) asArray ] raise: SQLiteClosed
]

{ #category : 'tests' }
LazySQLiteTest >> testCloseAfterARestart [
	"Cursors of lazyQuery: and of lazyRowsWith: that read rows ahead before a restart of the image close without an error (an early stop after a restart, or a direct close), and the sequences signal SQLiteClosed until the connection is reopened"

	| db statement cursors |
	db := self fill: self memory rows: 1000.
	statement := db prepare: 'SELECT x FROM t'.
	cursors := {
		           (db lazyQuery: 'SELECT x FROM t') cursor.
		           (statement lazyRowsWith: #( )) cursor }.
	cursors do: [ :each | self assert: (each next at: 1) equals: 1 ].
	self restartUnder: db.
	cursors do: [ :each |
		each close.
		self assert: each isClosed ].
	self should: [ (db lazyQuery: 'SELECT x FROM t') asArray ] raise: SQLiteClosed.
	self should: [ (statement lazyRowsWith: #( )) asArray ] raise: SQLiteClosed
]

{ #category : 'helpers' }
LazySQLiteTest >> track: aConnection [

	aConnection
		timeout: 10 seconds;
		busyTimeout: 1 second.
	connections add: aConnection.
	^ aConnection
]
