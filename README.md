# lazy.st

Opt-in lazy sequences for Pharo 12 to 15 (64-bit), native and WebAssembly.

```smalltalk
((1 to: 1000000) lazy select: [ :x | x isPrime ]) first: 10.
(1 lazyFrom collect: [ :x | x * x ]) takeWhile: [ :x | x < 100 ].
aReadStream lazy reject: [ :line | line isEmpty ].
```

A `LazySequence` is a recipe: a source and stages that compute nothing until a terminal asks
for the elements, one element at a time through the whole pipeline, stopping as early as the
terminal can and closing what it opened before it answers (also on an error, a non-local
return or `Process>>terminate`). Pharo's eager collections are not changed: every method that
the packages add to a class of another package has a selector that begins with `lazy`
(`Collection>>lazy`, `Stream>>lazy`, `Integer>>lazyFrom`), and nothing of Pharo is overridden
(checked when the packages load and by `LazyExtensionsTest`).

## API

Sources: `aCollection lazy`, `aStream lazy` (once-only), `anInteger lazyFrom`, and
`LazySequence on:`, `fromStream:`, `generate:` (`[ :end | ... the next element, or end ]`),
`iterate:from:`, `from:`, `from:by:`, `repeat:`, `repeat:times:`, `empty`, `concat:`.

Stages (each answers a new sequence): `collect:`, `select:`, `reject:`, `take:`, `takeWhile:`,
`drop:`, `dropWhile:`, `flatCollect:`, `withIndexCollect:`, `zip:`, `zip:with:`, `,`, `chunked:`,
`tap:`.

Terminals: `do:`, `asArray`, `asOrderedCollection`, `as:`, `inject:into:`, `detect:`,
`detect:ifNone:`, `anySatisfy:`, `allSatisfy:`, `noneSatisfy:`, `first`, `first:`, `ifEmpty:`,
`isEmpty`, `notEmpty`, `count`, `count:`, `sum`, `sum:`, `max`, `min`, `includes:`, `cursor`.

`LazyCursor` (from `cursor`): `next` (nil at the end), `nextIfEnd:`, `atEnd`, `peek`, `next:`,
`do:`, `upToEnd`, `close`, `isClosed`.

The class comments of `LazySequence`, `LazyCursor` and `LazyAlreadyConsumed` give the rules:
the order of side effects (element by element; `atEnd`/`peek` compute one element ahead),
early stops, once-only sources (a second terminal signals `LazyAlreadyConsumed`; probing
terminals such as `isEmpty` consume them: use one cursor), errors (`LazyError` for misuse,
close errors ignored while the stack unwinds), and infinite sources (no hidden limit).

## Loading

```smalltalk
Metacello new
	baseline: 'Lazy';
	repository: 'tonel://<path to lazy.st>/src';
	load: #( 'Core' )
```

Groups: `Core` (`Lazy`), `Tests` (`Lazy-Tests`), `default` (both).

## Scripts

- `scripts/run-tests.sh <vm-dir> <image>`: loads `Core` and `Tests` into a copy of the image
  (`scripts/load.st`, with its checks) and runs the tests (`scripts/run-tests.st`); `<vm-dir>`
  is a native VM directory or the `node/` directory of a WebAssembly build.
- `scripts/eager-regression.sh <vm-dir> <image>`: times Pharo's eager collection operations
  (`collect:`, `select:`, `reject:`, `detect:ifNone:`, `inject:into:`, `do:`, `with:collect:`,
  `first:`, `allSatisfy:` on Array, OrderedCollection, Interval, ByteString, Set, Dictionary of
  10, 1000 and 1,000,000 elements; `scripts/eager-regression.st`) on copies of an image without
  and with lazy.st, pinned to one core, in pairs of heap layouts that differ only by what was
  loaded with Metacello, a dummy package or lazy.st (on Cog any change to an image moves eager
  timings by several per cent: the script's header says why), and flags a cell when the best
  layout with lazy.st is more than 2 % slower than the slowest one without it.

## Changes

- 2026-12-05: package `Lazy` (sequences, sources, stages, terminals, `LazyCursor`, errors),
  `Lazy-Tests`, the test and load scripts; the eager regression check.

## License

MIT (see `LICENSE`).
