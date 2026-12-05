"bench.st - run LazyBenchmark (group Benchmarks of BaselineOfLazy) in an image where it is loaded.

	LAZY_N=1000000 pharo --headless X.image --no-default-preferences st bench.st

LAZY_N       the number of source elements (1000000 by default: the references are for it)
LAZY_REPS    the samples per case (5 by default)
LAZY_REPEAT  the runs of a W2 pipeline per sample (100 by default)

It prints the lines of LazyBenchmark>>runOn: (see its class comment) and quits.  No exclamation
mark in this file: the chunk reader of st would split there."

| environment benchmark |
environment := OSEnvironment current.
benchmark := (Smalltalk at: #LazyBenchmark) new.
benchmark
	n: (environment at: 'LAZY_N' ifAbsent: [ '1000000' ]) asNumber;
	reps: (environment at: 'LAZY_REPS' ifAbsent: [ '5' ]) asNumber;
	repeat: (environment at: 'LAZY_REPEAT' ifAbsent: [ '100' ]) asNumber.
benchmark runOn: Stdio stdout.
Stdio stdout flush.
Smalltalk quitPrimitive
