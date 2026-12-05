"load.st - load Lazy with Metacello from this repository (lazy.st), with its checks.

	LAZY_ST_DIR=<lazy.st> LAZY_GROUPS='Core Tests' \
	pharo --headless X.image --no-default-preferences st --save --quit load.st

LAZY_ST_DIR   the repository, by default the directory above the one of this file, when the
              command line names it (the st command of Pharo 15 takes nothing but its file, so
              the directories come in the environment)
LAZY_GROUPS   the groups of BaselineOfLazy to load, separated by spaces ('Core Tests' by default)

Before the load it records every method of the image whose selector begins with lazy (class and
selector).  It prints

	Lazy: loaded, groups <groups>, packages <names>
	Lazy: extensions <Class>>#selector ...
	Lazy: test packages <name>...

and exits with status 1, before the image is saved, when the repository is missing, the load
fails, a method of a Lazy package uses an undeclared variable, or an extension method of a Lazy
package (a method on a class that no Lazy package defines) has a selector that does not begin
with lazy, or replaced a method that the image had before the load: nothing of Pharo is
overridden or recompiled.  Metacello's warnings are printed and resumed.  Metacello makes UUIDs
for the packages it loads: the VM needs its UUIDPlugin.  No exclamation mark in this file: the
chunk reader of st would split there."

| environment out fail lineEnd script repository groups before packages ownClasses methods undeclared extensions wrong tests |
environment := OSEnvironment current.
out := Stdio stdout.
lineEnd := OSPlatform current lineEnding.
fail := [ :message |
	Stdio stderr nextPutAll: 'load-lazy: '; nextPutAll: message; nextPutAll: lineEnd; flush.
	Smalltalk exitFailure ].
repository := (environment at: 'LAZY_ST_DIR' ifAbsent: [ nil ])
	ifNil: [
		script := CommandLineArguments new arguments
			detect: [ :each | each endsWith: 'load.st' ]
			ifNone: [ fail value: 'LAZY_ST_DIR is not set' ].
		script asFileReference asAbsolute parent parent ]
	ifNotNil: [ :path | path asFileReference ].
repository := repository / 'src'.
(repository / 'BaselineOfLazy') isDirectory ifFalse: [
	fail value: 'no ' , (repository / 'BaselineOfLazy') fullName ].
groups := ((environment at: 'LAZY_GROUPS' ifAbsent: [ 'Core Tests' ]) substrings: ' ') asArray.
groups ifEmpty: [ fail value: 'LAZY_GROUPS names no group' ].

"every method of the image whose selector begins with lazy, before the load"
before := Set new.
Smalltalk allClassesAndTraits do: [ :each |
	{ each. each classSide } do: [ :behavior |
		behavior selectors do: [ :selector |
			(selector beginsWith: 'lazy') ifTrue: [ before add: behavior name , '>>' , selector ] ] ] ].

[ [ Metacello new
	baseline: 'Lazy';
	repository: 'tonel://' , repository fullName;
	load: groups ]
	on: Warning
	do: [ :warning |
		out nextPutAll: 'Lazy: '; nextPutAll: warning class name; nextPutAll: ' ';
			nextPutAll: (warning messageText ifNil: [ '' ]) asString; nextPutAll: lineEnd; flush.
		warning resume ] ]
	on: Error
	do: [ :error | fail value: 'loading ' , groups printString , ': ' , error description ].

packages := (PackageOrganizer default packageNames select: [ :each |
	each = 'Lazy' or: [ each beginsWith: 'Lazy-' ] ]) asSortedCollection asArray.
packages ifEmpty: [ fail value: 'no Lazy package after the load' ].
tests := packages select: [ :each | each endsWith: 'Tests' ].
methods := packages flatCollect: [ :each | each asPackage methods ].
undeclared := methods select: [ :method | method usesUndeclareds ].
undeclared ifNotEmpty: [
	fail value: 'undeclared variables in ' , (undeclared collect: [ :method | method printString ]) asArray printString ].
ownClasses := (packages flatCollect: [ :each | each asPackage definedClasses ]) asIdentitySet.
extensions := (packages flatCollect: [ :each | each asPackage extensionMethods ]) reject: [ :method |
	ownClasses includes: method methodClass instanceSide ].
wrong := extensions reject: [ :method | method selector beginsWith: 'lazy' ].
wrong ifNotEmpty: [
	fail value: 'extension selectors without lazy: ' , (wrong collect: [ :method | method printString ]) asArray printString ].
wrong := extensions select: [ :method | before includes: method methodClass name , '>>' , method selector ].
wrong ifNotEmpty: [
	fail value: 'extensions that replaced a method of the image: ' , (wrong collect: [ :method | method printString ]) asArray printString ].

out
	nextPutAll: 'Lazy: loaded, groups '; nextPutAll: groups printString;
	nextPutAll: ', packages '; nextPutAll: packages printString; nextPutAll: lineEnd;
	nextPutAll: 'Lazy: extensions'.
(extensions collect: [ :method | method printString ]) asSortedCollection do: [ :each |
	out nextPutAll: ' '; nextPutAll: each ].
out nextPutAll: lineEnd; nextPutAll: 'Lazy: test packages'.
tests do: [ :each | out nextPutAll: ' '; nextPutAll: each ].
out nextPutAll: lineEnd; flush.
