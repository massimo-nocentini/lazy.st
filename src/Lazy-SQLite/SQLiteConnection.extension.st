Extension { #name : 'SQLiteConnection' }

{ #category : '*Lazy-SQLite' }
SQLiteConnection >> lazyQuery: sql [
	"A re-iterable lazy sequence of the rows of the single statement sql: each terminal runs it again, through a cursor of my statement cache that it closes when it ends or stops early (see LazySQLiteQuery)"

	^ self lazyQuery: sql with: #(  )
]

{ #category : '*Lazy-SQLite' }
SQLiteConnection >> lazyQuery: sql with: values [
	"A re-iterable lazy sequence of the rows of the single statement sql with the parameters values (copied now): each terminal runs it again (see LazySQLiteQuery)"

	^ LazySQLiteQuery on: self sql: sql values: values
]
