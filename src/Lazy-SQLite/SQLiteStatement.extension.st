Extension { #name : 'SQLiteStatement' }

{ #category : '*Lazy-SQLite' }
SQLiteStatement >> lazyRowsWith: values [
	"A re-iterable lazy sequence of my rows with the parameters values (copied now): each terminal binds them and reads my rows again; I have one cursor at a time, so a terminal that opens me while my cursor is open signals LazyCursorInUse (see LazySQLiteQuery)"

	^ LazySQLiteQuery onStatement: self values: values
]
