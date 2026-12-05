"pcre2-bench.st - run LazyPCRE2Benchmark (group PCRE2Benchmarks of BaselineOfLazy) in an image where it is loaded, with pcre2.st (PCRE2MatchCursor).

	pharo --headless X.image --no-default-preferences st pcre2-bench.st

LAZY_COUNT   the numbers of the subject (1000000 by default)
LAZY_REPS    the samples per case (5 on the Cog VM, 3 on the StackInterpreter by default)
LAZY_REPEAT  the early stops per sample (50 by default)

It prints the lines of LazyPCRE2Benchmark>>runOn: (see its class comment), ending with 'LAZY B7: ... PASS' or FAIL, and quits.  No exclamation mark in this file: the chunk reader of st would split there."

| environment benchmark |
environment := OSEnvironment current.
benchmark := (Smalltalk at: #LazyPCRE2Benchmark) new.
benchmark
	count: (environment at: 'LAZY_COUNT' ifAbsent: [ '1000000' ]) asNumber;
	reps: (environment at: 'LAZY_REPS' ifAbsent: [ benchmark isCog ifTrue: [ '5' ] ifFalse: [ '3' ] ]) asNumber;
	repeat: (environment at: 'LAZY_REPEAT' ifAbsent: [ '50' ]) asNumber.
benchmark runOn: Stdio stdout.
Stdio stdout flush.
Smalltalk quitPrimitive
