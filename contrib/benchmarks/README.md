# Repeatable directory traversal fixture

Generate a synthetic tree without downloading a repository or using personal files:

```sh
workdir=$(mktemp -d)
rustc --edition=2024 contrib/benchmarks/fixture.rs -O -o "$workdir/fd-bench-fixture"
"$workdir/fd-bench-fixture" "$workdir/tree"
cargo build --release --locked
hyperfine --warmup 5 \
  "target/release/fd --threads=1 --type=file . '$workdir/tree'" \
  "target/release/fd --type=file . '$workdir/tree'"
```

The generator uses a fixed seed, varying directory widths and up to four levels
of nesting. It refuses to reuse an existing destination. This fixture compares
traversal over identical paths; it does not model filesystem fragmentation or
cold-cache performance. When comparing versions, use the same generated tree
for both binaries. Delete the temporary directory when finished.

To isolate traversal shape, pass `wide` or `deep` after the destination
(e.g. `"$workdir/fd-bench-fixture" "$workdir/deep" deep`). Both profiles create
365 directories and 3,650 files with the same content: `wide` puts every
directory directly under the root, while `deep` puts them in 73 five-level
chains. The default `mixed` profile keeps the original varied tree.

To compare two builds with single-threaded searches across all three profiles:

```sh
contrib/benchmarks/compare.sh /path/to/baseline/fd /path/to/candidate/fd
```

Before timing anything, the runner checks both builds against the files
actually present in all three fixtures. It measures output sent to a null device and output drained through a
pipe, or written to a temporary regular file. File measurements include
writes but do not require a durable flush to disk. It requires Rust and a Hyperfine version supporting `--output pipe`.
A third argument sets the number of timed runs per command (default 10).
A fourth sets the thread count for both builds (default 1); the same count
is used when verifying their search results. For example, to measure 10
runs per command using 4 threads:

```sh
contrib/benchmarks/compare.sh /path/to/baseline/fd /path/to/candidate/fd 10 4
```
