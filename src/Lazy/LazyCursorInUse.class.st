"
I am signalled when a source that can have one open cursor at a time (a prepared statement, for instance) is opened while its cursor is open.
"
Class {
	#name : 'LazyCursorInUse',
	#superclass : 'LazyError',
	#category : 'Lazy-Errors',
	#package : 'Lazy',
	#tag : 'Errors'
}
