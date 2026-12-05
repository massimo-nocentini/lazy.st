Extension { #name : 'String' }

{ #category : '*Lazy-PCRE2' }
String >> lazyMatchesOf: aPattern [
	"A re-iterable lazy sequence of the PCRE2Matches of aPattern (a String, compiled now, once, and kept by PCRE2RegexCache as for pcre2AllMatches:; or a PCRE2Regex) in me (see LazyPCRE2Matches)"

	^ (PCRE2 regexFor: aPattern) lazyMatchesIn: self
]
