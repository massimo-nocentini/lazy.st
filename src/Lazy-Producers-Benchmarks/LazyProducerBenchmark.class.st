"
I am the benchmark of lazy sequences over native producers, and the gate G-L of the design (pipelines P1-P6, tests T1-T5): a file database `t(x INTEGER, y INTEGER, s TEXT)` of `rows` rows (a million by default; x from 1, y = 3x, s = 'name' , x) and the same rows as CSV bytes (`x,3x,namex`, 25.4 MB for a million), in `dataDirectory`.

- P1 SQLite full: `((db lazyQuery: 'SELECT x, y, s FROM t') select: [ :r | (r at: 1) odd ]) inject: 0 into: [ :a :r | a + (r at: 2) ]` (`P1-lazy`; `P1-lazy-pull` reads the same pipeline with a cursor), against the hand loop over `(db query: ...) do:` (`P1-hand`) and eager `((db rowsOf: ...) select: ...) inject:into:` (`P1-eager`).
- P2 SQLite early stop: P1's sequence, `take: 1000`, `asArray` (`P2-lazy` at the default limits, `P2-lazy-b4096` at 4096 rows per batch: 2000 rows read, as `select:` keeps one in two; with a sqlite.st that has `SQLiteLimits>>firstBatchRows`, both start at its 16 rows and double up to their cap, 256 or 4096), against a hand loop with a non-local exit (`P2-hand`); and the first 1000 rows without `select:` (`P2-lazy-rows1000`, against `next` 1000 times and `close`: `P2-hand-rows1000`); `repeat` pipelines per sample.
- P3 CSV full: `(SimdCSV lazyRecordsFrom: bytes configure: [ :r | r addIntegerField; addIntegerField; addField ]) select: ... inject:into:` (`P3-lazy`, `P3-lazy-pull`), against the reader's `do:` (`P3-hand`) and `upToEnd` then `select:`/`inject:into:` (`P3-eager`).
- P4 CSV early stop: P3's sequence, `take: 1000` (`P4-lazy`), against a loop of the reader's `next` and `close` (`P4-hand`).
- P5 memory: the growth of the heap (`Smalltalk vm memorySize`, parameter 3) and of the used old space (`oldSpace - freeOldSpaceSize`) during P1 and P3, lazy and eager, at `rows // 10` and `rows` rows, after a full GC and a warm-up run, and the used old space retained after a full GC that follows the run.
- P6 correctness: a query whose row 1000 fails delivers 999 rows then a `SQLiteError` at 1, 7, 256 and 4096 rows per batch, by push and by pull; another connection writes right after `take: 10`.

Each timed case of a part (sqlite, csv) runs once to warm up; then `reps` rounds (5 by default) take one sample of every case of the part in turn, each after a full GC; the best sample of a case counts (see `time:on:`). One line per case:

	GL <case> <ms per pipeline> ms <ns per row> ns/row check <value>

then `GL-MEM` and `GL-T5` lines, and the gate (thresholds of the design, per VM: Cog, or the StackInterpreter of the WebAssembly VM):

	GATE T1 <P1|P3> lazy/hand <ratio> (<= 1.10): PASS|FAIL
	GATE T2 <P1|P3> eager/lazy <ratio> (>= 1.5 on Cog, 1.15 else): PASS|FAIL
	GATE T3 P2 <ms> ms (<= 0.5 ms on Cog, 2 ms else): PASS|FAIL
	GATE T4 <P1|P3> used <+-bytes> at <n>, <+-bytes> at <n/10> (<= 1.2x, or 64 KiB more), <g> full GCs, retained <bytes> (<= 64 KiB): PASS|FAIL
	GATE T5 ...: PASS|FAIL
	LAZY GATE: <VM> rows=<n>: PASS|FAIL

T4 judges the growth of the used old space during a lazy pipeline (SPEC 2.6: memory O(batch), not O(N)), read right after the run, before any GC: at a million rows at most 1.2 times the one at a tenth of the rows (a negative one counts as 0), or 64 KiB more (0.07 bytes a row), with no full GC during the run (a full GC would hide what the run made); and, apart, the old space that the run retains (used after a full GC that follows it, against before it) is at most 64 KiB, a leak check. A pipeline that keeps a few bytes per row, also only until its end, fails; the eager pipelines, which hold every row, are printed, not judged. The heap growth (whole segments: free old space absorbs megabytes without one) is printed, not judged. The gate is judged at a million rows only; `parts` runs a subset (sqlite, csv, memory, correctness).

	LazyProducerBenchmark new dataDirectory: FileLocator imageDirectory asFileReference; runOn: Transcript
"
Class {
	#name : 'LazyProducerBenchmark',
	#superclass : 'Object',
	#instVars : [
		'rows',
		'reps',
		'repeat',
		'dataDirectory',
		'parts',
		'results',
		'memory',
		'correctness',
		'csvCache'
	],
	#category : 'Lazy-Producers-Benchmarks',
	#package : 'Lazy-Producers-Benchmarks'
}

{ #category : 'data' }
LazyProducerBenchmark >> csv: anInteger [
	"The CSV bytes of anInteger rows (kept for the last size asked)"

	(csvCache notNil and: [ csvCache key = anInteger ]) ifTrue: [ ^ csvCache value ].
	csvCache := nil.
	csvCache := anInteger -> (String new: anInteger * 24 streamContents: [ :out |
		             1 to: anInteger do: [ :i |
			             out
				             print: i;
				             nextPut: $,;
				             print: i * 3;
				             nextPutAll: ',name';
				             print: i;
				             lf ] ]) asByteArray.
	^ csvCache value
]

{ #category : 'cases' }
LazyProducerBenchmark >> csvCasesOn: aStream [

	| csv configure odd seq |
	csv := self csv: rows.
	configure := [ :reader |
	             reader
		             addIntegerField;
		             addIntegerField;
		             addField ].
	odd := [ :record | (record at: 1) odd ].
	seq := (SimdCSV lazyRecordsFrom: csv configure: configure) select: odd.
	aStream
		nextPutAll: 'csv ';
		print: csv size;
		nextPutAll: ' bytes, backend ';
		print: SimdCSV implementationName;
		cr;
		flush.
	self time: {
			{ 'P3-hand'. 1. rows. [
			  | reader sum |
			  reader := SimdCSVReader on: csv.
			  configure value: reader.
			  sum := 0.
			  reader do: [ :record | (record at: 1) odd ifTrue: [ sum := sum + (record at: 2) ] ].
			  sum ] }.
			{ 'P3-lazy'. 1. rows. [ seq inject: 0 into: [ :sum :record | sum + (record at: 2) ] ] }.
			{ 'P3-lazy-pull'. 1. rows. [ self sumOfCursor: seq cursor ] }.
			{ 'P3-eager'. 1. rows. [
			  | reader |
			  reader := SimdCSVReader on: csv.
			  configure value: reader.
			  (reader upToEnd select: odd) inject: 0 into: [ :sum :record | sum + (record at: 2) ] ] }.
			{ 'P4-hand'. repeat. 2000. [
			  | reader out record |
			  reader := SimdCSVReader on: csv.
			  configure value: reader.
			  out := OrderedCollection new.
			  [ out size < 1000 and: [ (record := reader next) notNil ] ] whileTrue: [ (odd value: record) ifTrue: [ out add: record ] ].
			  reader close.
			  self sumOf: out ] }.
			{ 'P4-lazy'. repeat. 2000. [ self sumOf: (seq take: 1000) asArray ] } } on: aStream
]

{ #category : 'accessing' }
LazyProducerBenchmark >> dataDirectory: aFileReference [

	dataDirectory := aFileReference asFileReference
]

{ #category : 'data' }
LazyProducerBenchmark >> databaseOf: anInteger [
	"The path of the database of anInteger rows, made when it is missing"

	| file db |
	file := dataDirectory / ('lz-' , anInteger printString , '.db').
	file exists ifTrue: [ ^ file fullName ].
	dataDirectory ensureCreateDirectory.
	db := SQLite open: file fullName.
	[
	db execute: 'CREATE TABLE t(x INTEGER, y INTEGER, s TEXT)'.
	db execute: 'INSERT INTO t WITH RECURSIVE c(x) AS (SELECT 1 UNION ALL SELECT x + 1 FROM c WHERE x < ' , anInteger printString
		, ') SELECT x, x * 3, ''name'' || x FROM c' ] ensure: [ db close ].
	^ file fullName
]

{ #category : 'gate' }
LazyProducerBenchmark >> gateOn: aStream [
	"Print the gate lines; answer whether every test that ran passed"

	| failed line ms cog |
	cog := self isCog.
	failed := OrderedCollection new.
	line := [ :test :text :ok |
	        ok ifFalse: [ failed add: test ].
	        aStream
		        nextPutAll: 'GATE ';
		        nextPutAll: test;
		        nextPutAll: ' ';
		        nextPutAll: text;
		        nextPutAll: ': ';
		        nextPutAll: (ok
				         ifTrue: [ 'PASS' ]
				         ifFalse: [ 'FAIL' ]);
		        cr;
		        flush ].
	ms := [ :case | (results detect: [ :each | each first = case ] ifNone: [ nil ]) ifNotNil: [ :each | each second ] ].
	#( 'P1' 'P3' ) do: [ :p |
		(ms value: p , '-lazy') ifNotNil: [ :lazy |
			| hand eager |
			hand := ms value: p , '-hand'.
			eager := ms value: p , '-eager'.
			line
				value: 'T1 ' , p
				value: 'lazy/hand ' , (lazy / hand printShowingDecimalPlaces: 3) , ' (<= 1.10)'
				value: lazy / hand <= 1.1.
			line
				value: 'T2 ' , p
				value: 'eager/lazy ' , (eager / lazy printShowingDecimalPlaces: 3) , ' (>= ' , (cog
						  ifTrue: [ '1.5' ]
						  ifFalse: [ '1.15' ]) , ')'
				value: eager / lazy
					>= (cog
							 ifTrue: [ 1.5 ]
							 ifFalse: [ 1.15 ]) ] ].
	(ms value: 'P2-lazy') ifNotNil: [ :early |
		| limit |
		limit := cog
			         ifTrue: [ 0.5 ]
			         ifFalse: [ 2 ].
		line value: 'T3 P2' value: (early printShowingDecimalPlaces: 3) , ' ms (<= ' , limit printString , ' ms)' value: early <= limit ].
	#( 'P1-lazy' 'P3-lazy' ) do: [ :case |
		| large small |
		large := memory at: case -> rows ifAbsent: [ nil ].
		small := memory at: case -> (rows // 10) ifAbsent: [ nil ].
		(large notNil and: [ small notNil ]) ifTrue: [
			line
				value: 'T4 ' , (case copyFrom: 1 to: 2)
				value: 'used ' , (self signed: large second) , ' at ' , rows printString , ', ' , (self signed: small second) , ' at '
					, (rows // 10) printString , ' (<= 1.2x, or 64 KiB more), ' , large fourth printString , ' full GCs, retained '
					, large third printString , ' (<= 64 KiB)'
				value: (self t4Large: large small: small) ] ].
	correctness ifNotNil: [ :list | line value: 'T5' value: list size printString , ' checks' value: (list allSatisfy: [ :each | each ]) ].
	aStream
		nextPutAll: 'LAZY GATE: ';
		nextPutAll: (cog
				 ifTrue: [ 'Cog' ]
				 ifFalse: [ 'StackInterpreter' ]);
		nextPutAll: ' rows=';
		print: rows;
		nextPutAll: ': ';
		nextPutAll: (failed isEmpty
				 ifTrue: [ 'PASS' ]
				 ifFalse: [ 'FAIL (' , (' ' join: failed) , ')' ]);
		cr;
		flush.
	^ failed isEmpty
]

{ #category : 'data' }
LazyProducerBenchmark >> t4Large: large small: small [
	"T4 on two answers of memoryOf: (at rows and at a tenth of them): the used old space grows during the run by at most 1.2 times, or 64 KiB more than, at a tenth of the rows (a negative growth counts as 0), with no full GC during the run; and the run retains at most 64 KiB"

	| base |
	base := small second max: 0.
	^ large second <= (base * 1.2 max: base + 65536) and: [ large fourth = 0 and: [ large third <= 65536 ] ]
]

{ #category : 'initialization' }
LazyProducerBenchmark >> initialize [

	super initialize.
	rows := 1000000.
	reps := 5.
	repeat := 50.
	dataDirectory := FileSystem workingDirectory.
	parts := #( 'sqlite' 'csv' 'memory' 'correctness' ).
	results := OrderedCollection new.
	memory := Dictionary new
]

{ #category : 'testing' }
LazyProducerBenchmark >> isCog [

	^ Smalltalk vm version lines first beginsWith: 'CoInterpreter'
]

{ #category : 'cases' }
LazyProducerBenchmark >> memoryOn: aStream [
	"P5: the growth of the heap and of the used old space during each pipeline, at a tenth of the rows and at rows"

	{
		(rows // 10).
		rows } do: [ :n |
		| db sql csv configure odd |
		db := SQLite open: (self databaseOf: n).
		sql := 'SELECT x, y, s FROM t'.
		csv := self csv: n.
		configure := [ :reader |
		             reader
			             addIntegerField;
			             addIntegerField;
			             addField ].
		odd := [ :record | (record at: 1) odd ].
		[
		{
			('P1-lazy' -> [ ((db lazyQuery: sql) select: odd) inject: 0 into: [ :sum :row | sum + (row at: 2) ] ]).
			('P1-eager' -> [ ((db rowsOf: sql) select: odd) inject: 0 into: [ :sum :row | sum + (row at: 2) ] ]).
			('P3-lazy' -> [ ((SimdCSV lazyRecordsFrom: csv configure: configure) select: odd) inject: 0 into: [ :sum :record | sum + (record at: 2) ] ]).
			('P3-eager' -> [
			 | reader |
			 reader := SimdCSVReader on: csv.
			 configure value: reader.
			 (reader upToEnd select: odd) inject: 0 into: [ :sum :record | sum + (record at: 2) ] ]) } do: [ :case |
			| growth |
			growth := self memoryOf: case value.
			memory at: case key -> n put: growth.
			aStream
				nextPutAll: 'GL-MEM ';
				nextPutAll: case key;
				nextPutAll: ' n=';
				print: n;
				nextPutAll: ' heap ';
				nextPutAll: (self signed: growth first);
				nextPutAll: ' used ';
				nextPutAll: (self signed: growth second);
				nextPutAll: ' retained ';
				print: growth third;
				nextPutAll: ' fullGCs ';
				print: growth fourth;
				cr;
				flush ] ] ensure: [ db close ] ]
]

{ #category : 'running' }
LazyProducerBenchmark >> memoryOf: aBlock [
	"{ growth of the heap. growth of the used old space. used old space retained. full GCs } while aBlock runs, after a warm-up run and a full GC. The heap and the used old space are read right after the run, garbage included (T4 judges the used old space, with no full GC during the run); the retained space is the used old space after a full GC that follows the run, against the one before it: what the run left reachable (T4's leak check)"

	| vm heap used fullGCs heapGrowth usedGrowth runGCs |
	vm := Smalltalk vm.
	aBlock value.
	Smalltalk garbageCollect.
	heap := vm memorySize.
	used := vm oldSpace - vm freeOldSpaceSize.
	fullGCs := vm parameterAt: 7.
	aBlock value.
	heapGrowth := vm memorySize - heap.
	usedGrowth := vm oldSpace - vm freeOldSpaceSize - used.
	runGCs := (vm parameterAt: 7) - fullGCs.
	Smalltalk garbageCollect.
	^ {
		  heapGrowth.
		  usedGrowth.
		  (vm oldSpace - vm freeOldSpaceSize - used).
		  runGCs }
]

{ #category : 'accessing' }
LazyProducerBenchmark >> parts: aCollection [
	"The parts to run: sqlite, csv, memory, correctness"

	parts := aCollection
]

{ #category : 'accessing' }
LazyProducerBenchmark >> repeat: anInteger [
	"The early-stop pipelines per sample (50 by default)"

	repeat := anInteger
]

{ #category : 'accessing' }
LazyProducerBenchmark >> reps: anInteger [

	reps := anInteger
]

{ #category : 'accessing' }
LazyProducerBenchmark >> results [
	"{ case. ms per pipeline. ns per row. check } for each timed case"

	^ results
]

{ #category : 'accessing' }
LazyProducerBenchmark >> rows: anInteger [

	rows := anInteger
]

{ #category : 'running' }
LazyProducerBenchmark >> runOn: aStream [
	"Run the parts, print a line for each case and the gate; answer whether the gate passed"

	aStream
		nextPutAll: 'VM ';
		nextPutAll: Smalltalk vm version lines first;
		nextPutAll: ' rows=';
		print: rows;
		nextPutAll: ' reps=';
		print: reps;
		nextPutAll: ' repeat=';
		print: repeat;
		cr;
		flush.
	(parts includes: 'sqlite') ifTrue: [ self sqliteCasesOn: aStream ].
	(parts includes: 'csv') ifTrue: [ self csvCasesOn: aStream ].
	(parts includes: 'memory') ifTrue: [ self memoryOn: aStream ].
	(parts includes: 'correctness') ifTrue: [ self t5On: aStream ].
	^ self gateOn: aStream
]

{ #category : 'cases' }
LazyProducerBenchmark >> sqliteCasesOn: aStream [

	| path db db4096 sql odd seq |
	path := self databaseOf: rows.
	db := SQLite open: path.
	db4096 := SQLite open: path.
	db4096 limits: (db4096 limits
			 rowsPerBatch: 4096;
			 yourself).
	sql := 'SELECT x, y, s FROM t'.
	odd := [ :row | (row at: 1) odd ].
	seq := (db lazyQuery: sql) select: odd.
	aStream
		nextPutAll: 'sqlite ';
		print: rows;
		nextPutAll: ' rows, ';
		print: db limits rowsPerBatch;
		nextPutAll: ' rows per batch';
		cr;
		flush.
	[
	self time: {
			{ 'P1-hand'. 1. rows. [
			  | sum |
			  sum := 0.
			  (db query: sql) do: [ :row | (row at: 1) odd ifTrue: [ sum := sum + (row at: 2) ] ].
			  sum ] }.
			{ 'P1-lazy'. 1. rows. [ seq inject: 0 into: [ :sum :row | sum + (row at: 2) ] ] }.
			{ 'P1-lazy-pull'. 1. rows. [ self sumOfCursor: seq cursor ] }.
			{ 'P1-eager'. 1. rows. [ ((db rowsOf: sql) select: odd) inject: 0 into: [ :sum :row | sum + (row at: 2) ] ] }.
			{ 'P2-hand'. repeat. 2000. [
			  | out |
			  out := OrderedCollection new.
			  [ :exit |
			  (db query: sql) do: [ :row |
				  (row at: 1) odd ifTrue: [
					  out add: row.
					  out size = 1000 ifTrue: [ exit value ] ] ] ] valueWithExit.
			  self sumOf: out ] }.
			{ 'P2-lazy'. repeat. 2000. [ self sumOf: (seq take: 1000) asArray ] }.
			{ 'P2-lazy-b4096'. repeat. 2000. [ self sumOf: (((db4096 lazyQuery: sql) select: odd) take: 1000) asArray ] }.
			{ 'P2-hand-rows1000'. repeat. 1000. [
			  | cursor out |
			  cursor := db query: sql.
			  out := (1 to: 1000) collect: [ :i | cursor next ].
			  cursor close.
			  self sumOf: out ] }.
			{ 'P2-lazy-rows1000'. repeat. 1000. [ self sumOf: ((db lazyQuery: sql) take: 1000) asArray ] } } on: aStream ] ensure: [
		db close.
		db4096 close ]
]

{ #category : 'running' }
LazyProducerBenchmark >> sumOf: aCollection [

	^ aCollection inject: 0 into: [ :sum :each | sum + (each at: 2) ]
]

{ #category : 'running' }
LazyProducerBenchmark >> sumOfCursor: aCursor [

	| sum each |
	sum := 0.
	[ (each := aCursor next) notNil ] whileTrue: [ sum := sum + (each at: 2) ].
	^ sum
]

{ #category : 'cases' }
LazyProducerBenchmark >> t5On: aStream [
	"P6: the row that fails comes after the 999 before it at every batch size, by push and by pull; a writer commits right after take: 10"

	| db failing a b path |
	correctness := OrderedCollection new.
	failing := 'WITH RECURSIVE c(x) AS (SELECT 1 UNION ALL SELECT x + 1 FROM c WHERE x < 5000) SELECT x, CASE WHEN x = 1000 THEN abs(-9223372036854775807 - 1) ELSE x END FROM c'.
	db := SQLite memory.
	[
	#( 1 7 256 4096 ) do: [ :size |
		| seq |
		db limits: (db limits
				 rowsPerBatch: size;
				 yourself).
		seq := db lazyQuery: failing.
		{
			('push' -> [ :each | seq do: each ]).
			('pull' -> [ :each |
			 | cursor row |
			 cursor := seq cursor.
			 [ (row := cursor next) notNil ] whileTrue: [ each value: row ] ]) } do: [ :way |
			| count error ok |
			count := 0.
			error := [
			         way value value: [ :row | count := count + 1 ].
			         nil ]
				         on: SQLiteError
				         do: [ :e | e return: e ].
			ok := count = 999 and: [ error notNil ].
			correctness add: ok.
			aStream
				nextPutAll: 'GL-T5 rowsPerBatch ';
				print: size;
				nextPutAll: ' ';
				nextPutAll: way key;
				nextPutAll: ': ';
				print: count;
				nextPutAll: ' rows, then ';
				nextPutAll: (error
						 ifNil: [ 'no error' ]
						 ifNotNil: [ error class name , ' ' , error messageText ]);
				nextPutAll: (ok
						 ifTrue: [ ' ok' ]
						 ifFalse: [ ' WRONG' ]);
				cr;
				flush ] ] ] ensure: [ db close ].
	path := dataDirectory / 'lz-early.db'.
	path ensureDelete.
	a := SQLite open: path fullName.
	b := SQLite open: path fullName.
	[
	| seq result |
	b busyTimeout: 0.
	a execute: 'CREATE TABLE t(x INTEGER)'.
	a execute: 'INSERT INTO t WITH RECURSIVE c(x) AS (SELECT 1 UNION ALL SELECT x + 1 FROM c WHERE x < 10000) SELECT x FROM c'.
	seq := a lazyQuery: 'SELECT x FROM t'.
	result := [
	          (seq take: 10) asArray.
	          b execute: 'INSERT INTO t VALUES (0)'.
	          'committed' ]
		          on: SQLiteError
		          do: [ :e | e return: e class name , ' ' , e messageText ].
	correctness add: result = 'committed'.
	aStream
		nextPutAll: 'GL-T5 a writer after take: 10: ';
		nextPutAll: result;
		nextPutAll: ' (host ';
		print: SQLite host;
		nextPutAll: ')';
		cr;
		flush ] ensure: [
		a close.
		b close.
		path ensureDelete ]
]

{ #category : 'running' }
LazyProducerBenchmark >> time: anArray on: aStream [
	"Time the cases of anArray ({ label. runs per sample. rows that one run reads. block }; ns/row divides by those rows: 2000 for take: 1000 after select: of one row in two, 1000 for take: 1000 alone): each runs once to warm up, then reps rounds take one sample of every case in turn (so that a case is not favoured by its place: the WebAssembly VM of node tiers its code up while it runs, and on one core that takes seconds), each sample after a full GC (so that the garbage of a case, a million eager rows, is not collected in the samples of the next one); the best sample of each case counts. Record and print them"

	| checks best |
	checks := anArray collect: [ :case |
		          Smalltalk garbageCollect.
		          case fourth value ].
	best := Array new: anArray size.
	reps timesRepeat: [
		anArray withIndexDo: [ :case :index |
			| start elapsed |
			Smalltalk garbageCollect.
			start := Time microsecondClockValue.
			case second timesRepeat: [ case fourth value ].
			elapsed := Time microsecondClockValue - start.
			best at: index put: ((best at: index)
					 ifNil: [ elapsed ]
					 ifNotNil: [ :previous | previous min: elapsed ]) ] ].
	anArray withIndexDo: [ :case :index |
		| ms perRow |
		ms := (best at: index) / 1000.0 / case second.
		perRow := (best at: index) * 1000.0 / case second / case third.
		results add: {
				case first.
				ms.
				perRow.
				(checks at: index) }.
		aStream
			nextPutAll: 'GL ';
			nextPutAll: case first;
			nextPutAll: ' ';
			nextPutAll: (ms printShowingDecimalPlaces: 3);
			nextPutAll: ' ms ';
			nextPutAll: (perRow printShowingDecimalPlaces: 1);
			nextPutAll: ' ns/row check ';
			print: (checks at: index);
			cr;
			flush ]
]

{ #category : 'printing' }
LazyProducerBenchmark >> signed: anInteger [
	"anInteger printed with its sign, + for 0 and above"

	^ anInteger < 0
		  ifTrue: [ anInteger printString ]
		  ifFalse: [ '+' , anInteger printString ]
]
