"
I check that Lazy changes nothing of Pharo: every method that a Lazy package adds to a class that no Lazy package defines (an extension) has a selector that begins with lazy, and no class of the image outside the Lazy packages, in the hierarchy of the extended class (its superclasses and its subclasses), defines that selector: the extension overrides nothing and is overridden by nothing, and Pharo's eager methods (collect:, select:, do: ...) are untouched. scripts/load.st also checks, at the load, that no extension replaced a method that the image had before.
"
Class {
	#name : 'LazyExtensionsTest',
	#superclass : 'TestCase',
	#category : 'Lazy-Tests',
	#package : 'Lazy-Tests'
}

{ #category : 'helpers' }
LazyExtensionsTest >> extensions [
	"The extension methods of the Lazy packages"

	| packages ownClasses |
	packages := self lazyPackages.
	ownClasses := (packages flatCollect: [ :each | each definedClasses ]) asIdentitySet.
	^ (packages flatCollect: [ :each | each extensionMethods ]) reject: [ :method | ownClasses includes: method methodClass instanceSide ]
]

{ #category : 'helpers' }
LazyExtensionsTest >> isLazyPackage: aPackage [

	^ aPackage name = 'Lazy' or: [ aPackage name beginsWith: 'Lazy-' ]
]

{ #category : 'helpers' }
LazyExtensionsTest >> lazyPackages [

	^ (PackageOrganizer default packageNames select: [ :each | each = 'Lazy' or: [ each beginsWith: 'Lazy-' ] ]) asArray collect: [ :each | each asPackage ]
]

{ #category : 'tests' }
LazyExtensionsTest >> testCoreExtensions [

	| names |
	names := ('Lazy' asPackage extensionMethods collect: [ :method | method methodClass name , '>>' , method selector ]) asSet.
	self assert: names equals: #( 'Collection>>lazy' 'Stream>>lazy' 'Integer>>lazyFrom' ) asSet
]

{ #category : 'tests' }
LazyExtensionsTest >> testExtensionSelectorsBeginWithLazy [

	self extensions do: [ :method | self assert: (method selector beginsWith: 'lazy') description: method printString ]
]

{ #category : 'tests' }
LazyExtensionsTest >> testExtensionsOverrideNothing [

	self extensions do: [ :method |
		| class |
		class := method methodClass.
		self assert: (self isLazyPackage: method package) description: method printString.
		class allSuperclasses do: [ :each |
			self deny: (each includesSelector: method selector) description: method printString , ' overrides ' , each name ].
		class allSubclasses do: [ :each |
			(each includesSelector: method selector) ifTrue: [
				self assert: (self isLazyPackage: (each >> method selector) package) description: method printString , ' is overridden in ' , each name ] ] ]
]

{ #category : 'tests' }
LazyExtensionsTest >> testEagerMethodsUntouched [
	"No method of the eager protocol of the collections and streams belongs to a Lazy package"

	| selectors |
	selectors := #( #collect: #select: #reject: #detect:ifNone: #inject:into: #do: #with:collect: #first: #allSatisfy: #anySatisfy: #flatCollect: #withIndexCollect: #first #isEmpty #notEmpty #includes: #count: #sum #sum: #max #min #asArray #next #atEnd #upToEnd #, ).
	{ Collection. Stream } do: [ :root |
		root withAllSubclasses do: [ :class |
			selectors do: [ :selector |
				(class includesSelector: selector) ifTrue: [
					self deny: (self isLazyPackage: (class >> selector) package) description: class name , '>>' , selector ] ] ] ]
]
