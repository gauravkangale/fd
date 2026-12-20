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
