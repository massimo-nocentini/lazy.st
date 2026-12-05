"
I am an adaptive batch size: `next` answers the first size (16 by default), then twice the previous one, up to a cap (256 by default), and the cap from then on. A small first batch makes an early stop cheap (`take: 10` reads 16 rows, not 256); the cap amortises a full scan.

	growth := LazyGrowth first: 16 cap: 4096.
	growth next.    ""16""
	growth next.    ""32""
	growth reset.   ""the next one is 16 again""

A producer that wants this policy may copy me: the producers' repositories do not depend on lazy.st.
"
Class {
	#name : 'LazyGrowth',
	#superclass : 'Object',
	#instVars : [
		'first',
		'cap',
		'current'
	],
	#category : 'Lazy-Sources',
	#package : 'Lazy',
	#tag : 'Sources'
}

{ #category : 'instance creation' }
LazyGrowth class >> first: anInteger cap: aCap [
	"Sizes from anInteger, doubling up to aCap (integers, 1 <= anInteger <= aCap)"

	((anInteger isInteger and: [ aCap isInteger ]) and: [ anInteger >= 1 and: [ aCap >= anInteger ] ]) ifFalse: [
		^ LazyError signal: 'LazyGrowth needs integers 1 <= first <= cap, not ' , anInteger printString , ' and ' , aCap printString ].
	^ self basicNew setFirst: anInteger cap: aCap
]

{ #category : 'instance creation' }
LazyGrowth class >> new [

	^ self first: 16 cap: 256
]

{ #category : 'accessing' }
LazyGrowth >> cap [

	^ cap
]

{ #category : 'accessing' }
LazyGrowth >> first [

	^ first
]

{ #category : 'accessing' }
LazyGrowth >> next [
	"The next size: the first one, then the double of the previous one, at most the cap"

	| size |
	size := current.
	current := current * 2 min: cap.
	^ size
]

{ #category : 'accessing' }
LazyGrowth >> peek [
	"The size that next will answer"

	^ current
]

{ #category : 'printing' }
LazyGrowth >> printOn: aStream [

	aStream
		nextPutAll: 'a LazyGrowth (';
		print: first;
		nextPutAll: ' doubling to ';
		print: cap;
		nextPutAll: ', next ';
		print: current;
		nextPut: $)
]

{ #category : 'initialization' }
LazyGrowth >> reset [
	"Start again from the first size"

	current := first
]

{ #category : 'initialization' }
LazyGrowth >> setFirst: anInteger cap: aCap [

	first := anInteger.
	cap := aCap.
	current := anInteger
]
