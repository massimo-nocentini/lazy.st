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
`iterate:from:`, `from:`, `from:by:`, `repeat:`, `repeat:times:`, `opening:`, `openingCursor:`,
`empty`, `concat:`.

Stages (each answers a new sequence): `collect:`, `select:`, `reject:`, `take:`, `takeWhile:`,
`drop:`, `dropWhile:`, `flatCollect:`, `withIndexCollect:`, `zip:`, `zip:with:`, `,`, `chunked:`,
`tap:`, `skipFailed:`, `skipFailed:do:`.

Terminals: `do:`, `asArray`, `asOrderedCollection`, `as:`, `inject:into:`, `detect:`,
`detect:ifNone:`, `anySatisfy:`, `allSatisfy:`, `noneSatisfy:`, `first`, `first:`, `ifEmpty:`,
`isEmpty`, `notEmpty`, `count`, `count:`, `sum`, `sum:`, `max`, `min`, `includes:`, `cursor`.

`LazyCursor` (from `cursor`): `next` (nil at the end), `nextIfEnd:`, `atEnd`, `peek`, `next:`,
`do:`, `upToEnd`, `close`, `isClosed`.

Native sources: `LazySequence opening: aBlock` reads the batch source that `aBlock` answers at
each terminal (`nextBatch`: a non-empty collection of the next elements, or nil at the end, a
failure signalled at the call that reaches the failed element; `close`; optionally
`canSkipFailed`/`skipFailed`), through `LazyBatchCursor`; `openingCursor: aBlock` reads an object
with `next` (nil at the end) and `close`. The producers' `Lazy-` packages build on them.
`LazyGrowth` is a batch-size policy (16, doubling, up to a cap) that a producer may copy.
`skipFailed: exceptions do: aBlock` skips the failures of such sources when they can skip them
(never the errors of the stages' blocks).

The class comments of `LazySequence`, `LazyCursor` and `LazyAlreadyConsumed` give the rules:
the order of side effects (element by element; `atEnd`/`peek` compute one element ahead),
early stops, once-only sources (a second terminal signals `LazyAlreadyConsumed`; probing
terminals such as `isEmpty` consume them: use one cursor), errors (`LazyError` for misuse,
close errors ignored while the stack unwinds and on an early stop, signalled after a normal end),
and infinite sources (no hidden limit).

## Loading

```smalltalk
Metacello new
	baseline: 'Lazy';
	repository: 'tonel://<path to lazy.st>/src';
	load: #( 'Core' )
```

Groups: `Core` (`Lazy`), `Tests` (`Lazy-Tests`), `Benchmarks` (`Lazy-Benchmarks`), `default`
(`Core` and `Tests`).

## Scripts

- `scripts/run-tests.sh <vm-dir> <image>`: loads `Core` and `Tests` into a copy of the image
  (`scripts/load.st`, with its checks) and runs the tests (`scripts/run-tests.st`); `<vm-dir>`
  is a native VM directory or the `node/` directory of a WebAssembly build.
- `scripts/bench.sh <vm-dir> <image>`: loads `Core` and `Benchmarks` into a copy of the image and
  runs `LazyBenchmark` pinned to one core (`LAZY_CORE`, 41 by default): the pipeline
  `collect:`/`select:` over a million integers, summed whole (W1) or after `take: 1000` (W2), by
  pull (`cursor`, `next`) and push (`do:`, `inject:into:`), against a loop that calls the same
  blocks, Pharo's eager `collect:`/`select:`, and the numbers that the design's prototype measured
  on the same kind of VM.
- `scripts/eager-regression.sh <vm-dir> <image>`: times Pharo's eager collection operations
  (`collect:`, `select:`, `reject:`, `detect:ifNone:`, `inject:into:`, `do:`, `with:collect:`,
  `first:`, `allSatisfy:` on Array, OrderedCollection, Interval, ByteString, Set, Dictionary of
  10, 1000 and 1,000,000 elements; `scripts/eager-regression.st`) on copies of an image without
  and with lazy.st, pinned to one core, in pairs of heap layouts that differ only by what was
  loaded with Metacello, a dummy package or lazy.st (on Cog any change to an image moves eager
  timings by several per cent: the script's header says why), and marks a cell when the best
  layout with lazy.st is more than 2 % slower than the slowest one without it. Every image is
  built in one directory and runs from one directory per round, emptied and given a fresh copy
  of the image before each run, with a new random name each round: the path and what earlier
  runs left beside an image (`pharo-local`) move eager timings too; each cell runs on its own
  (all machine code thrown away before it, no other process running), since where the JIT puts
  the methods moved single cells by up to 25 % between two saves of one image. Marked cells are rerun
  (`EAGER_CONFIRM` rounds, 4 by default); the check fails when a cell is still marked after its
  rerun or when the geometric mean of all cells is more than 2 % slower. A run of some cells
  only (`EAGER_CELLS`) decides on its marked cells, not on their geometric mean, and keeps the
  whole run's samples; `EAGER_AFTER_ST` adds a Smalltalk file to the images with lazy.st (a
  producer change measured with it). `scripts/eager-regression-test.sh` checks those verdicts
  on made-up timings.

## Changes

- 2026-12-05: package `Lazy` (sequences, sources, stages, terminals, `LazyCursor`, errors),
  `Lazy-Tests`, the test and load scripts; the eager regression check.
- 2026-12-05: `Lazy-Benchmarks` (`LazyBenchmark`, `scripts/bench.sh`); faster pull: an Interval
  of integers is read by addition, `LazyCursor>>next`/`nextIfEnd:`/`do:` read the chain directly,
  `take:` tests its count before the end.
- 2026-12-05: native sources: `LazySequence opening:` (`LazyBatchCursor`) and `openingCursor:`
  (`LazyOpenedCursor`), `LazyGrowth`, `skipFailed:`/`skipFailed:do:`; the early stops of the pull
  path (`take:`, `takeWhile:`, `zip:`) ignore close errors as the push path does; tests over a fake
  batch source (`LazyFakeBatchSpec`), which also joins the sources of every stage test.
- 2026-12-05: `take: n` over a source that ends at its n-th pull lets the chain close the source
  normally, so its close errors are signalled by pull as by push (they were ignored by pull).
- 2026-12-05: the eager regression check fails on a single eager operation that stays more than
  2 % slower after a rerun (not only on the geometric mean), and runs every image from a path of
  the same length.
- 2026-12-05: the eager regression check runs every image from one place per round (a fresh copy
  in an emptied directory with a random name), so a directory's name or leftovers no longer mark
  cells, and each cell on its own (machine code thrown away before it, at timingPriority - 1);
  a run of chosen cells (`EAGER_CELLS`) no longer fails on their geometric mean nor
  overwrites the whole run's samples; `EAGER_AFTER_ST`; `EAGER_ROUNDS=0` builds the images only.

## License

MIT (see `LICENSE`).
