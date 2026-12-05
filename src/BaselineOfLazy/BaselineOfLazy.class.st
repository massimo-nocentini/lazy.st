"
The baseline of Lazy (lazy.st): opt-in lazy sequences for Pharo 12 to 15. `aCollection lazy select: [ ... ] take: 10` describes a pipeline that runs only when a terminal (`do:`, `asArray`, `detect:ifNone:`, ...) asks for its elements, stops as early as the terminal can, and closes what it opened at once. Nothing of Pharo changes: the eager `select:`/`collect:` stay as they are, and every method that the packages add to a class of another package has a selector that begins with `lazy`.

## Groups

- `Core` (the package `Lazy`: the sequences, their sources, stages and terminals, the cursors and the errors);
- `Tests` (`Lazy-Tests`);
- `Benchmarks` (`Lazy-Benchmarks`: `LazyBenchmark`, the pipelines of the design study against its prototype's numbers);
- `default` loads `Core` and `Tests`.

## Dependencies

None: the packages need nothing but the stock images.
"
Class {
	#name : 'BaselineOfLazy',
	#superclass : 'BaselineOf',
	#category : 'BaselineOfLazy',
	#package : 'BaselineOfLazy'
}

{ #category : 'baselines' }
BaselineOfLazy >> baseline: spec [
	<baseline>
	spec for: #common do: [
		spec
			package: 'Lazy';
			package: 'Lazy-Tests' with: [ spec requires: #( 'Lazy' ) ];
			package: 'Lazy-Benchmarks' with: [ spec requires: #( 'Lazy' ) ].
		spec
			group: 'Core' with: #( 'Lazy' );
			group: 'Tests' with: #( 'Lazy-Tests' );
			group: 'Benchmarks' with: #( 'Lazy-Benchmarks' );
			group: 'default' with: #( 'Core' 'Tests' ) ]
]
