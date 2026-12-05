"
The baseline of Lazy (lazy.st): opt-in lazy sequences for Pharo 12 to 15. `aCollection lazy select: [ ... ] take: 10` describes a pipeline that runs only when a terminal (`do:`, `asArray`, `detect:ifNone:`, ...) asks for its elements, stops as early as the terminal can, and closes what it opened at once. Nothing of Pharo changes: the eager `select:`/`collect:` stay as they are, and every method that the packages add to a class of another package has a selector that begins with `lazy`.

## Groups

- `Core` (the package `Lazy`: the sequences, their sources, stages and terminals, the cursors and the errors);
- `Tests` (`Lazy-Tests`);
- `Benchmarks` (`Lazy-Benchmarks`: `LazyBenchmark`, the pipelines of the design study against its prototype's numbers);
- `SQLite` (`Lazy-SQLite`: `SQLiteConnection>>lazyQuery:`, `lazyQuery:with:`, `SQLiteStatement>>lazyRowsWith:`, `SQLiteCursor>>lazy`; and `Lazy-SQLite-Tests`);
- `SimdCSV` (`Lazy-SimdCSV`: `SimdCSV class>>lazyRecordsFrom:`, `lazyRecordsFrom:configure:`, `SimdCSVReader>>lazy`; and `Lazy-SimdCSV-Tests`);
- `ProducerBenchmarks` (`Lazy-Producers-Benchmarks`: `LazyProducerBenchmark`, the pipelines and the gate G-L of the design over SQLite and SimdCSV; `Lazy-Producers-Benchmarks-Tests`: its measuring parts);
- `PCRE2` (`Lazy-PCRE2`: `PCRE2Regex>>lazyMatchesIn:`, `lazyMatchesIn:from:`, `lazyRangesIn:`, `String>>lazyMatchesOf:`; and `Lazy-PCRE2-Tests`);
- `PCRE2Benchmarks` (`Lazy-PCRE2-Benchmarks`: `LazyPCRE2Benchmark`, the early stop and the full walk over a million matches);
- `WebFetch` (`Lazy-WebFetch`: `WebFetchBodyStream>>lazyChunks`, `lazyLines`, `lazyLinesMaxBytes:`; and `Lazy-WebFetch-Tests`);
- `default` loads `Core` and `Tests`.

## Dependencies

`Core`, `Tests` and `Benchmarks` need nothing but the stock images. `SQLite` needs sqlite.st (with `SQLiteCursor>>nextBatch`, its batch source protocol), `SimdCSV` needs simdcsv.st (with the public `SimdCSVReader>>nextBatch`) and `PCRE2` needs pcre2.st (with `PCRE2MatchCursor`) already in the image, as in the batteries image; `WebFetch` needs web-fetch.st's packages `WebFetch` and `WebFetch-Tests` (its group `default`, in the batteries image too). The baseline does not load them, and the producers' repositories do not depend on this one.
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
			package: 'Lazy-Benchmarks' with: [ spec requires: #( 'Lazy' ) ];
			package: 'Lazy-SQLite' with: [ spec requires: #( 'Lazy' ) ];
			package: 'Lazy-SQLite-Tests' with: [ spec requires: #( 'Lazy-SQLite' ) ];
			package: 'Lazy-SimdCSV' with: [ spec requires: #( 'Lazy' ) ];
			package: 'Lazy-SimdCSV-Tests' with: [ spec requires: #( 'Lazy-SimdCSV' ) ];
			package: 'Lazy-Producers-Benchmarks' with: [ spec requires: #( 'Lazy-SQLite' 'Lazy-SimdCSV' ) ];
			package: 'Lazy-Producers-Benchmarks-Tests' with: [ spec requires: #( 'Lazy-Producers-Benchmarks' ) ];
			package: 'Lazy-PCRE2' with: [ spec requires: #( 'Lazy' ) ];
			package: 'Lazy-PCRE2-Tests' with: [ spec requires: #( 'Lazy-PCRE2' ) ];
			package: 'Lazy-PCRE2-Benchmarks' with: [ spec requires: #( 'Lazy-PCRE2' ) ];
			package: 'Lazy-WebFetch' with: [ spec requires: #( 'Lazy' ) ];
			package: 'Lazy-WebFetch-Tests' with: [ spec requires: #( 'Lazy-WebFetch' ) ].
		spec
			group: 'Core' with: #( 'Lazy' );
			group: 'Tests' with: #( 'Lazy-Tests' );
			group: 'Benchmarks' with: #( 'Lazy-Benchmarks' );
			group: 'SQLite' with: #( 'Lazy-SQLite' 'Lazy-SQLite-Tests' );
			group: 'SimdCSV' with: #( 'Lazy-SimdCSV' 'Lazy-SimdCSV-Tests' );
			group: 'ProducerBenchmarks' with: #( 'Lazy-Producers-Benchmarks' 'Lazy-Producers-Benchmarks-Tests' );
			group: 'PCRE2' with: #( 'Lazy-PCRE2' 'Lazy-PCRE2-Tests' );
			group: 'PCRE2Benchmarks' with: #( 'Lazy-PCRE2-Benchmarks' );
			group: 'WebFetch' with: #( 'Lazy-WebFetch' 'Lazy-WebFetch-Tests' );
			group: 'default' with: #( 'Core' 'Tests' ) ]
]
