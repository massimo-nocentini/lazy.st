"producer-bench.st - run LazyProducerBenchmark (group ProducerBenchmarks of BaselineOfLazy: the pipelines P1-P6 and the gate G-L) in an image where it is loaded, with sqlite.st and simdcsv.st.

	LAZY_DATA=<dir> pharo --headless X.image --no-default-preferences st producer-bench.st

LAZY_DATA    the directory of the databases (lz-<rows>.db, made when missing; the working directory by default)
LAZY_ROWS    the rows (1000000 by default: the gate is judged for them)
LAZY_REPS    the samples per case (5 on the Cog VM, 3 on the StackInterpreter by default, as the gate says)
LAZY_REPEAT  the early-stop pipelines per sample (50 by default)
LAZY_PARTS   the parts, separated by commas (sqlite,csv,memory,correctness by default)

It prints the lines of LazyProducerBenchmark>>runOn: (see its class comment), ending with 'LAZY GATE: ... PASS' or FAIL, and quits.  No exclamation mark in this file: the chunk reader of st would split there."

| environment benchmark |
environment := OSEnvironment current.
benchmark := (Smalltalk at: #LazyProducerBenchmark) new.
benchmark
	rows: (environment at: 'LAZY_ROWS' ifAbsent: [ '1000000' ]) asNumber;
	reps: (environment at: 'LAZY_REPS' ifAbsent: [ benchmark isCog ifTrue: [ '5' ] ifFalse: [ '3' ] ]) asNumber;
	repeat: (environment at: 'LAZY_REPEAT' ifAbsent: [ '50' ]) asNumber;
	dataDirectory: (environment at: 'LAZY_DATA' ifAbsent: [ FileSystem workingDirectory fullName ]) asFileReference;
	parts: ((environment at: 'LAZY_PARTS' ifAbsent: [ 'sqlite,csv,memory,correctness' ]) substrings: ',') asArray.
benchmark runOn: Stdio stdout.
Stdio stdout flush.
Smalltalk quitPrimitive
