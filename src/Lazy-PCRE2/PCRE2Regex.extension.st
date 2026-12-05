Extension { #name : 'PCRE2Regex' }

{ #category : '*Lazy-PCRE2' }
PCRE2Regex >> lazyMatchesIn: aSubject [
	"A re-iterable lazy sequence of my PCRE2Matches in aSubject: each terminal searches again, through a PCRE2MatchCursor, as far as it needs (see LazyPCRE2Matches)"

	^ self lazyMatchesIn: aSubject from: 1
]

{ #category : '*Lazy-PCRE2' }
PCRE2Regex >> lazyMatchesIn: aSubject from: anIndex [
	"A re-iterable lazy sequence of my PCRE2Matches in aSubject from the character index anIndex (see LazyPCRE2Matches)"

	^ LazyPCRE2Matches regex: self subject: aSubject from: anIndex
]

{ #category : '*Lazy-PCRE2' }
PCRE2Regex >> lazyRangesIn: aSubject [
	"A re-iterable lazy sequence of the Intervals of my matches in aSubject, as matchingRangesIn: answers them (see LazyPCRE2Matches)"

	^ LazyPCRE2Matches rangesOf: self subject: aSubject
]
