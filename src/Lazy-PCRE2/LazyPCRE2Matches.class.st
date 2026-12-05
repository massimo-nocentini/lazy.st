"
I am the source of `aPCRE2Regex lazyMatchesIn: aSubject` (`lazyMatchesIn:from:`, and `aString lazyMatchesOf: aPattern`) and of `aPCRE2Regex lazyRangesIn: aSubject`: the matches of the regex in the subject (`PCRE2Match`es, or Intervals for `lazyRangesIn:`), read through the `PCRE2MatchCursor` that each terminal opens (`matchCursorIn:from:`, `rangeCursorIn:`; the batch source protocol: `nextBatch`, `close`). I am re-iterable: each terminal searches again, so it sees the subject as it is then (it is not copied).

The matches come a batch at a time, 16 for the first call of the plugin and twice as many after each call that filled its buffer, up to 4096: an early stop (`take: 1000`, `detect:`, `first`) finds about the matches it takes, and a full walk costs about what `matchesIn:do:` costs. No image code runs while a batch is computed (the PCRE2Plugin has no callouts). A call that its time slice ended lets other processes run before the next one. A PCRE2 error after matches (a limit, the timeout) is signalled after them, at the pull that reaches it; the search cannot skip it (`canSkipFailed` is false). Errors of the arguments (a subject that is not one, an index outside it) come at the first pull of each terminal. After an image restart the pattern is compiled again: a recipe, and even a cursor that was open, goes on.
"
Class {
	#name : 'LazyPCRE2Matches',
	#superclass : 'LazyOpeningSource',
	#instVars : [
		'regex',
		'subject',
		'start',
		'ranges'
	],
	#category : 'Lazy-PCRE2',
	#package : 'Lazy-PCRE2'
}

{ #category : 'instance creation' }
LazyPCRE2Matches class >> regex: aRegex subject: aSubject from: anIndex [

	^ self new setRegex: aRegex subject: aSubject from: anIndex ranges: false
]

{ #category : 'instance creation' }
LazyPCRE2Matches class >> rangesOf: aRegex subject: aSubject [

	^ self new setRegex: aRegex subject: aSubject from: 1 ranges: true
]

{ #category : 'private' }
LazyPCRE2Matches >> openCursor [
	"A new PCRE2MatchCursor of the search"

	^ ranges
		  ifTrue: [ regex rangeCursorIn: subject ]
		  ifFalse: [ regex matchCursorIn: subject from: start ]
]

{ #category : 'printing' }
LazyPCRE2Matches >> printRecipeOn: aStream [

	aStream
		print: regex;
		nextPutAll: (ranges
				 ifTrue: [ ' lazyRangesIn: ' ]
				 ifFalse: [ ' lazyMatchesIn: ' ]);
		nextPutAll: (subject printStringLimitedTo: 40).
	start = 1 ifFalse: [
		aStream
			nextPutAll: ' from: ';
			print: start ]
]

{ #category : 'initialization' }
LazyPCRE2Matches >> setRegex: aRegex subject: aSubject from: anIndex ranges: aBoolean [

	regex := aRegex.
	subject := aSubject.
	start := anIndex.
	ranges := aBoolean.
	self setBlock: [ self openCursor ] kind: #batch
]
