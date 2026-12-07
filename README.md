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
`fromBatchSource:`, `fromCursor:` (once-only), `empty`, `concat:`.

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
with `next` (nil at the end) and `close`; `fromBatchSource:` and `fromCursor:` read such an object
that exists already, once. The producers' `Lazy-` packages build on them.
`LazyGrowth` is a batch-size policy (16, doubling, up to a cap) that a producer may copy.
`skipFailed: exceptions do: aBlock` skips the failures of such sources when they can skip them
(never the errors of the stages' blocks).

The class comments of `LazySequence`, `LazyCursor` and `LazyAlreadyConsumed` give the rules:
the order of side effects (element by element; `atEnd`/`peek` compute one element ahead),
early stops, once-only sources (a second terminal signals `LazyAlreadyConsumed`; probing
terminals such as `isEmpty` consume them: use one cursor), errors (`LazyError` for misuse,
close errors ignored while the stack unwinds and on an early stop, signalled after a normal end),
and infinite sources (no hidden limit).

## Producers

With sqlite.st and simdcsv.st in the image (their batch source protocol: `SQLiteCursor>>nextBatch`,
the public `SimdCSVReader>>nextBatch`), the groups `SQLite` and `SimdCSV` add:

```smalltalk
((db lazyQuery: 'SELECT x, y FROM t') select: [ :row | (row at: 1) odd ]) first: 10.
(db lazyQuery: 'SELECT * FROM t WHERE x > ?' with: { 5 }) collect: [ :row | row at: 2 ].
(aStatement lazyRowsWith: #()) count.
(db query: 'SELECT x FROM t') lazy.                       "once-only, from where the cursor is"
((SimdCSV lazyRecordsFrom: 'data.csv' asFileReference configure: [ :reader |
    reader skipHeader; addIntegerField; addField ]) select: [ :record | (record at: 1) > 10 ]) asArray.
(SimdCSVReader on: aStream) lazy.                         "once-only"
```

With pcre2.st in the image (its `PCRE2MatchCursor`), the group `PCRE2` adds:

```smalltalk
((PCRE2 compile: '\d+') lazyMatchesIn: aString) first: 10.      "PCRE2Matches"
(aRegex lazyMatchesIn: aSubject from: 100) collect: [ :m | m at: 1 ].
((aRegex lazyRangesIn: aSubject) select: [ :r | r size > 3 ]) take: 5.   "Intervals"
('a1b22c333' lazyMatchesOf: '\d+') count.                     "through PCRE2RegexCache"
```

`lazyQuery:` and `lazyRowsWith:` are re-iterable (each terminal runs the statement again;
`lazyQuery:` takes a statement of the connection's cache for each cursor, while a prepared
statement has one cursor at a time and signals `LazyCursorInUse` when it is opened inside its own
iteration). `lazyRecordsFrom:configure:` is re-iterable over a String, a ByteArray or a file (a new
reader, configured again, for each terminal) and once-only over a stream. Rows and records come a
batch at a time (for SQLite 16, 32, 64, 128, then 256 rows per batch, the connection's
`firstBatchRows` doubling to its `rowsPerBatch`, with a sqlite.st that has
`SQLiteLimits>>firstBatchRows`, 256 rows from the start with an older one; 64 KiB growing to 1 MiB
for SimdCSV, also after a header read by the configuration block, with a simdcsv.st that has
`startSmall`), so the producer's own image code (SQL functions, collations, converters) runs up to a
batch ahead of the consumer; an early stop closes the cursor or reader at once (another connection can then commit);
a failure is signalled after the elements before it. `skipFailed:` skips SimdCSV's bad records;
SQLite's cursor cannot skip (a failure resets its statement).
A handler that changes a SimdCSV reader's configuration (a separator, a dialect, a converter) and
lets the sequence go on loses no record: the record that an escaping error abandoned is read again,
from its start, with the new configuration, and each record comes at most once (simdcsv.st e95d735;
accepted as the semantics in Phase 2's decision D5). A reader, and so a once-only sequence over one,
belongs to one process at a time.

The PCRE2 sequences are re-iterable: each terminal searches the subject again, as it is then (it
is not copied), through a `PCRE2MatchCursor` whose batches grow from 16 matches a call of the
plugin to 4096, so `take: 1000` makes 6 calls (0.30 ms on Cog against 0.99 ms for the
non-local exit from `matchesIn:do:`, whose one call finds 4096 matches; 1.36 against 4.5 ms on
WebAssembly), and a full walk costs what `matchesIn:do:` costs. A PCRE2 error after matches (a
limit, the timeout) comes after them; the search cannot skip it. Time slices let other
processes run between two calls; after an image restart the pattern is compiled again and an
open cursor goes on from where it was.

With web-fetch.st (HTTP for Pharo on WebAssembly) in the image, the group `WebFetch` adds two
once-only sequences over the body of a streaming request (`WebFetchBodyStream`):

```smalltalk
(WebFetch request: url) stream: [ :body | (body lazyLines select: [ :line | line beginsWith: 'data: ' ]) first: 10 ].
(WebFetch request: url) stream: [ :body | body lazyChunks inject: 0 into: [ :sum :chunk | sum + chunk size ] ].
```

`lazyChunks` answers the bytes as the reads of the body deliver them (ByteArrays of at most 16 KiB);
`lazyLines` splits them on LF and CR LF, also across chunks, and decodes each line as WHATWG's UTF-8
decode does (as WebFetch's event sources and the browsers' `TextDecoder`: U+FFFD for a byte that is
not UTF-8, a byte order mark at the start of what it reads dropped: the start of the body when
nothing was read before); the last line without LF comes too. A line has at most 1 MiB before its LF
(`lazyLinesMaxBytes: n` sets another limit): a longer one signals `LazyWebFetchLineTooLong` after
the lines before it, without reading on, so a body without LF (binary data, a stream that never
ends) fails instead of filling memory. One `nextBatch` of the lines reads as many chunks as its next
line spans (it cannot answer a part of a line), the one exception to one read per `nextBatch`. Both
read from where the stream is, and close it when they end: at the end of the body the call finishes,
while an early stop (`take: 3`), an error or `terminate` aborts it, and the host stops reading. The
request is never made again: a second terminal of the same sequence signals `LazyAlreadyConsumed`,
and a new `lazyLines` or `lazyChunks` of the same stream reads on from where it is (nothing after
the end; `WebFetchAborted` once an early stop closed it). After a save and a restart, a cursor
answers what it holds, then signals `WebFetchSessionEnded` (WebFetch's error for a call of an ended
session). When no byte is there, `nextBatch` waits inside the body stream's read, on the semaphore
of its call that the host signals, so the process sleeps while the others run (on WebAssembly the VM
returns to the JavaScript event loop); nothing polls. In the UI process that wait freezes the UI, as
a blocking read does: fork the pipeline. Inside an FFI callback a read that would wait signals
`WebFetchInCallback` (bytes already there are read): a terminal then aborts the call while it
unwinds, and a `cursor` stays open and reads on after the callback. WebFetch reads over the network
only on WebAssembly: natively its requests signal `WebFetchUnavailable`, and the tests use the fake
host of WebFetch's own tests.

## Loading

```smalltalk
Metacello new
	baseline: 'Lazy';
	repository: 'tonel://<path to lazy.st>/src';
	load: #( 'Core' )
```

Groups: `Core` (`Lazy`), `Tests` (`Lazy-Tests`), `Benchmarks` (`Lazy-Benchmarks`), `SQLite`
(`Lazy-SQLite`, `Lazy-SQLite-Tests`), `SimdCSV` (`Lazy-SimdCSV`, `Lazy-SimdCSV-Tests`),
`ProducerBenchmarks` (`Lazy-Producers-Benchmarks`), `PCRE2` (`Lazy-PCRE2`, `Lazy-PCRE2-Tests`),
`PCRE2Benchmarks` (`Lazy-PCRE2-Benchmarks`), `WebFetch` (`Lazy-WebFetch`, `Lazy-WebFetch-Tests`),
`default` (`Core` and `Tests`). The producer groups need sqlite.st, simdcsv.st, pcre2.st and
web-fetch.st (its packages `WebFetch` and `WebFetch-Tests`) in the image already (the baseline does
not load them).

## Scripts

- `scripts/run-tests.sh <vm-dir> <image>`: loads `Core` and `Tests` into a copy of the image
  (`scripts/load.st`, with its checks) and runs the tests (`scripts/run-tests.st`); `<vm-dir>`
  is a native VM directory or the `node/` directory of a WebAssembly build.
- `scripts/webfetch-lane.sh <wasm-dir> <image> <pharo-vm>`: `Lazy-WebFetch` on the WebAssembly VM
  of node (`<wasm-dir>/node/pharo` of a pharo-vm build with WebFetch and the FFI), against the server
  of the VM's lane 81 (`<pharo-vm>/tests/wasm/lib/fetch-http.mjs`): `run-tests.sh` with the groups
  `Core Tests WebFetch` over an image with web-fetch.st (all tests pass and none is skipped: the live
  tests `LazyWebFetchLiveTest` go to the server), then `scripts/webfetch-callback.st`, the sequences
  while a real FFI callback runs (`lazy callback: N of N`). `run-tests.st` prints the skipped tests
  and gives the live tests the server of `WEB_FETCH_SERVER` or of the file `webfetch.lane`.
- `scripts/webfetch-bench.st` (run with `st --quit` in an image with web-fetch.st, pinned with
  taskset): WebFetch's eager reads of one body (`upToEnd`, `next:` 16 KiB at a time, `upToEnd` then
  decoded `lines`) and, when `Lazy-WebFetch` is loaded, `lazyChunks` and `lazyLines`, best of
  `LAZY_SAMPLES`; over the live server (WebAssembly, `/n?n=LAZY_BENCH_BYTES`) or the fake host of
  WebFetch's tests (natively: 8 MiB of 64-byte ASCII lines). To see that loading lazy.st changes
  none of WebFetch's eager reads, compare several images with and without it (layout pairs, as
  `scripts/eager-regression.sh` builds them), interleaved and run from one folder: one image of each
  differs by several percent from its memory layout alone.
- `scripts/bench.sh <vm-dir> <image>`: loads `Core` and `Benchmarks` into a copy of the image and
  runs `LazyBenchmark` pinned to one core (`LAZY_CORE`, 41 by default): the pipeline
  `collect:`/`select:` over a million integers, summed whole (W1) or after `take: 1000` (W2), by
  pull (`cursor`, `next`) and push (`do:`, `inject:into:`), against a loop that calls the same
  blocks, Pharo's eager `collect:`/`select:`, and the numbers that the design's prototype measured
  on the same kind of VM.
- `scripts/producer-bench.sh <vm-dir> <image>`: loads `Core` and `ProducerBenchmarks` into a copy
  of an image that has sqlite.st and simdcsv.st, and runs `LazyProducerBenchmark` pinned to one
  core (`LAZY_CORE`, 41 by default): the gate G-L of the design. Over a file database of a million
  rows and the same rows as 25.4 MB of CSV: full scans through `select:`/`inject:into:` (lazy, by
  push and by pull, against the producer's own `do:` and against eager `rowsOf:`/`upToEnd` then
  `select:`), early stops (`take: 1000`), the old space used during a run and retained after it at 1e5 and 1e6 rows, and the failure
  after 999 rows at 1, 7, 256 and 4096 rows per batch; then the verdict of T1-T5 (`LAZY GATE:`).
- `scripts/pcre2-bench.sh <vm-dir> <image>`: loads `Core`, `PCRE2` and `PCRE2Benchmarks` into a
  copy of an image that has pcre2.st, and runs `LazyPCRE2Benchmark` pinned to one core
  (`LAZY_CORE`, 41 by default): `\d+` over a million numbers, the first 1000 matches (by the
  non-local exit from `matchesIn:do:`, the cursor, `take: 1000` of `lazyMatchesIn:` and of
  `lazyRangesIn:`, against 1.31 ms on Cog and 4 ms on WebAssembly) and the full walk (lazy by push
  and by pull, the cursor, against `matchesIn:do:` and eager `matchesIn:`: lazy within 1.10x).
- `scripts/eager-regression.sh <vm-dir> <image>`: times Pharo's eager collection operations
  (`collect:`, `select:`, `reject:`, `detect:ifNone:`, `inject:into:`, `do:`, `with:collect:`,
  `first:`, `allSatisfy:` on Array, OrderedCollection, Interval, ByteString, Set, Dictionary of
  10, 1000 and 1,000,000 elements; `scripts/eager-regression.st`) on copies of an image without
  and with lazy.st, pinned to one core, in pairs of heap layouts that differ only by what was
  loaded with Metacello, a dummy package or lazy.st (on Cog any change to an image moves eager
  timings by several per cent: the script's header says why; each layout loads a probe class
  and a ByteArray of its own size first, so that what is loaded after them lands at other
  places in each layout, and the luck of those places does not repeat in every pair), and marks a cell when, in the
  median over the rounds and the pairs of layouts, the image with lazy.st is more than 2 %
  slower than the one without it in the same round, and in at least half of the pairs of
  layouts (2 of 3) the median over the rounds is more than 1 % slower. Every image is
  built in one directory and runs from one directory per round, emptied and given a fresh copy
  of the image before each run, with a new random name (and length) each round: the path and what earlier
  runs left beside an image (`pharo-local`) move eager timings too; each cell runs on its own
  (all machine code thrown away before it, no other process running), since where the JIT puts
  the methods moved single cells by up to 25 % between two saves of one image. Each round runs
  the cells in a new random order (the same for every image of the round), each sample's
  allocations start at a random offset, and a cell of a million elements first runs a sample,
  thrown away, and a full garbage collection before every sample: what ran before a cell, and
  where its allocations landed, moved it by up to 25 % too (the first cell, `collect:` over an
  Array of 10, took 13.9 or 17.3 ns per element in the same image). The images run in an order
  that alternates, round after round, which image of a layout pair runs first; a cell that takes
  one sample (above 5 s) does so in every image, as the first image run decided. Every cell more
  than 2 % slower in its paired median is rerun (`EAGER_CONFIRM` rounds, 4 by default) with
  decoys, cells drawn at random, so that it never runs alone, and the rerun's samples alone judge
  it; the check fails when a cell is marked after its rerun or when the geometric mean of all
  cells is more than 2 % slower. It covers Pharo's eager operations, not the producers' eager
  APIs, which each producer commit measures by its own A/B. A run of some cells
  only (`EAGER_CELLS`) decides on its marked cells, not on their geometric mean, and keeps the
  whole run's samples; `EAGER_AFTER_ST` adds a Smalltalk file to the images with lazy.st (a
  producer change measured with it). `scripts/eager-regression-test.sh` checks those verdicts
  on made-up timings.

## Measurements: gate G-L

The gate of the design (pharo-vm's Phase 2 specification, 2.6), run by `scripts/producer-bench.sh`
over a file database of a million rows and the same rows as 25.4 MB of CSV, on the native Cog VM
(best of 5) and the WebAssembly VM of node (best of 3), Pharo 15, 2026-12-06:

| test | rule | Cog | WebAssembly |
|---|---|---|---|
| T1 a lazy full scan against a hand loop over the producer | at most 1.10x | SQLite 1.020, SimdCSV 0.973 | 1.030, 0.931 |
| T2 eager (`rowsOf:`, `upToEnd`, then `select:`) against lazy | lazy at least 1.5x faster (1.15x) | 3.46x, 2.35x | 2.01x, 1.78x |
| T3 `take: 1000` of the million rows | at most 0.5 ms (2 ms) | 0.732 ms: **missed (1.46x)** | 2.64 ms: **missed (1.32x)** |
| T4 old space used during a run at 1e6 rows against 1e5 | at most 1.2x or 64 KiB more, no full GC, at most 64 KiB retained | +25,744 bytes, 0 GCs | +14,648 bytes, 0 GCs |
| T5 a failure after 999 rows at 1, 7, 256 and 4096 rows per batch | the rows, then the error | pass | pass |

T3's miss is the producer's own cost of its first rows: a hand loop of `next` over the same cursor
takes 0.723 ms (2.56 ms) and misses too. The user accepted it on 2026-12-05. `scripts/bench.sh`
compares the pipelines of three stages with the design's prototype, which measured 26 ns per
element by pull and 29 ns by push on Cog (192 and 143 on WebAssembly), against 157-229 ns for eager
`collect:`/`select:` over a million elements.

Loading lazy.st and the producers' batched cursors changes none of Pharo's eager collection
operations (`scripts/eager-regression.sh`, 150 cells, 3 layouts, every candidate rerun with decoys):
0 cells marked, geometric mean of the paired medians +0.3 % without vm-plugins-primitives.st's
overrides, and the 135 cells the overrides do not reach within -0.2 % to +0.3 % with them. The
producers' own eager APIs were measured by each producer's commits (SQLite at most 1.018, PCRE2
1.016, SimdCSV 0.993-1.007 paired).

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
- 2026-12-05: `Lazy-SQLite` (`lazyQuery:`, `lazyQuery:with:`, `lazyRowsWith:`, `SQLiteCursor>>lazy`)
  and `Lazy-SimdCSV` (`lazyRecordsFrom:`, `lazyRecordsFrom:configure:`, `SimdCSVReader>>lazy`) with
  their tests; `LazySequence fromBatchSource:`/`fromCursor:` (once-only native sources);
  `LazyProducerBenchmark` and `scripts/producer-bench.sh` (the gate G-L: T1, T2, T4, T5 pass on
  Cog and WebAssembly; T3 fails, as the producer's own early stop over the same 2000 rows does).
- 2026-12-05: the eager regression check marks a cell when the best layout with lazy.st is more
  than 2 % slower than the best one without it and every pair of layouts is more than 1 % slower
  (it compared the best with the slowest layout without lazy.st, so a slowdown of one operation
  smaller than the spread of the layouts, 5-30 % on some cells, was never marked).
- 2026-12-05: `LazyProducerBenchmark`'s ns/row of the early stops (P2, P4) divides by the rows
  that a run reads (2000, or 1000 for the `rows1000` cases), not by the rows of the data; tests of
  the benchmark's measuring parts in `Lazy-Producers-Benchmarks-Tests` (group `ProducerBenchmarks`).
- 2026-12-05: gate T4 judges the old space that the lazy pipelines retain after a full GC (at most
  1.2 times the one at a tenth of the rows, or 64 KiB more), not the growth of the heap, which free
  old space hid (a few bytes a row passed); `memoryOf:` answers it third.
- 2026-12-05: `Lazy-PCRE2` (`PCRE2Regex>>lazyMatchesIn:`, `lazyMatchesIn:from:`, `lazyRangesIn:`,
  `String>>lazyMatchesOf:`) with its tests, over pcre2.st's `PCRE2MatchCursor` (batches of 16
  growing to 4096 matches); `LazyPCRE2Benchmark` and `scripts/pcre2-bench.sh` (`take: 1000` in
  0.30 ms on Cog and 1.36 ms on WebAssembly, against 1.31 and 4 ms; a full walk at 1.0x
  `matchesIn:do:`).
- 2026-12-05: `Lazy-WebFetch` (`WebFetchBodyStream>>lazyChunks`, `lazyLines`: once-only, waiting
  inside `nextBatch` on the semaphore of the call, refused in an FFI callback) with its tests (the
  fake host natively and on WebAssembly, the live server of lane 81 on node);
  `scripts/webfetch-lane.sh`, `scripts/webfetch-callback.st`; `run-tests.st` prints skipped tests.
- 2026-12-05: `scripts/webfetch-bench.st`: WebFetch's eager reads with and without lazy.st, and the
  lazy ones.
- 2026-12-05: `lazyLines` splits a short read in a copy of its size: its searches no longer run over
  the 16 KiB buffer, so a chunk costs its size (64 KiB in 64-byte reads: 36.8 -> 1.19 ms on Cog).
- 2026-12-05: `lazyLines` lines have at most 1 MiB, `lazyLinesMaxBytes:` sets another limit; a
  longer line signals `LazyWebFetchLineTooLong` (a body without LF no longer fills memory).
- 2026-12-05: README: a byte order mark, a second sequence of one stream, the restart path
  (`LazyWebFetchTest>>testRestartEndsTheSequence`), comparing images by layout pairs.
- 2026-12-05: the texts of `LazySQLiteQuery`, `LazyProducerBenchmark` and this README say how
  SQLite batches come with sqlite.st's first batch (`SQLiteLimits>>firstBatchRows`: a cursor first
  read by `nextBatch` fetches 16 rows, then twice as many per call up to `rowsPerBatch`).
- 2026-12-05: the eager regression check no longer marks its first cell by luck: each round draws
  a new order of the cells (`EAGER_SEED`, `EAGER_SHUFFLE=0` for the fixed one), a throwaway sample
  runs before the first cell measured (`EAGER_WARMUP`), each sample's allocations start after a
  ByteArray of a random size (`EAGER_SHIFT`), and a cell of a million elements runs its samples once
  more, thrown away, then a full garbage collection, so that a rerun of a marked cell measures what
  the whole run measured (`first:` over an OrderedCollection of a million elements took 3.0 ns per
  element alone against 1.2 after other cells, so a rerun could never clear it); `EAGER_CELLS`
  alternatives match from the start of a word (`collect: Array 10 ` no longer reruns `with:collect:`);
  a cell is judged on the median over the rounds of after-M / before-M in the same round, not on
  the best sample of each image (one round that favoured every image without lazy.st marked
  cells that its five other rounds cleared); the samples carry their round (`before-0@1`).
- 2026-12-06: the eager regression check builds each layout with its probe class, and a ByteArray
  of M x 4,099 bytes, before the dummy package or lazy.st (they came last): lazy.st's objects then
  land at other places in each layout. With the probe last, identical code failed 4 runs of 5
  (one or two cells each, 1.06-1.14 in every pair and every confirming round); now 5 runs of 5
  from five work directories pass (0 cells marked, geometric means 0.999-1.001), and a planted
  slowdown of `collect:` is still marked (`collect:` over an Array and a ByteString of a million
  elements, FAIL).
- 2026-12-06: `zip:` ignores the close errors of the sequence that had not ended when the other
  one did, whichever is the receiver, by pull as by push, and with two failing closes signals the
  receiver's once (agy u3 A2, N1); `skipFailed:` takes Error classes and sets of them only (a
  Warning could never be skipped: A9); `LazyCursor on:` a stream's sequence consumes it (A7);
  `LazyCursor>>next:` takes an integer >= 0 (A11).
- 2026-12-06: `lazyRowsWith:` opens its cursor under the connection's Mutex: two processes that
  open it at once get one cursor and one `LazyCursorInUse` (one got `SQLiteMisuse`), and a closed
  statement or one of a previous session signals `SQLiteClosed` (not `LazyCursorInUse`) (agy u3
  A4); tests of two processes, of a closed statement and of cursors closed after a restart (A12).
- 2026-12-06: after `close`, `lazyLines`'s `nextBatch` answers nil, also after a line beyond the
  limit (it signalled `LazyWebFetchLineTooLong`), and the buffer of a long line is dropped (agy u3 A8).
- 2026-12-06: gate T4 judges the growth of the used old space during a lazy pipeline, before any
  GC, with no full GC during the run (SPEC 2.6: O(batch), not O(N)); the retained space is a
  separate leak check (at most 64 KiB). A pipeline that kept every row until its end passed the
  T4 of retained space (agy u3 A1).
- 2026-12-06: the eager regression check reruns every cell more than 2 % slower in its paired
  median (not only those slower in every layout), with decoy cells so that no cell is rerun alone,
  judges the rerun's samples alone, and marks a cell slower in half of the layouts (2 of 3); the
  images alternate which of a layout pair runs first; a cell that takes one sample (above 5 s)
  does so in every image, after a full garbage collection, as the first run decided; every sample
  of a million elements comes after a full garbage collection (agy u3 A5, N4; u7 A10).
- 2026-12-06: `lazyRecordsFrom:configure:` sends the reader `startSmall` before its configuration
  block: simdcsv.st 4c455ae starts small only at a first `nextBatch`, and a header read by the
  block would else start the reader in full batches (agy u3 A6).
- 2026-12-06: `LazySimdCSVTest>>#testHeaderInTheConfigurationStartsSmall` checks it (the units
  indexed for a first record after `skipHeader`); `LazySQLiteTest` waits with
  `waitTimeoutSeconds:` (Pharo 15 deprecates `waitTimeoutMSecs:` and rewrote the test at each run)
  (agy's review of workflow 4, A8, A9).
- 2026-12-06: the eager regression check reruns every cell above half the limit (1.01) after its
  first rounds, not only those above the limit (a planted 9 % slowdown of `collect:` over a
  ByteString of a million elements, paired 1.011 over 2 rounds, passed without a rerun); the table's
  best times and geomeans come from the first rounds alone, as documented; a cell taken in one sample
  gets the same collection before it in every image; `EAGER_REPORT=1` writes nothing into the work
  directory (agy's review of workflow 4, A3, A6).
- 2026-12-07: README: the gate G-L's numbers (Measurements) and SimdCSV's retry semantics
  (decision D5); `LazySimdCSVRecords`'s comment says it too.

## License

MIT (see `LICENSE`).
