#!/bin/sh
set -eu

script_dir=$(CDPATH= cd "$(dirname "$0")" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/bin"

# Simulate fd using find; simulate Hyperfine by tracking whether timing starts.
cat > "$work/fd" <<'SH'
#!/bin/sh
find "$5" -type f
SH
cat > "$work/no-deep-results" <<'SH'
#!/bin/sh
[ "$5" = deep ] || find "$5" -type f
SH
cat > "$work/bin/hyperfine" <<'SH'
#!/bin/sh
printf '%s\n' called >> "$BENCH_CALLS"
SH
chmod +x "$work/fd" "$work/no-deep-results" "$work/bin/hyperfine"

export PATH="$work/bin:$PATH"
export BENCH_CALLS="$work/hyperfine.calls"
sh "$script_dir/compare.sh" "$work/fd" "$work/fd" 2 > "$work/ok"
test "$(grep -c '^called$' "$BENCH_CALLS")" -eq 6
rm "$BENCH_CALLS"

# Two matching but wrong binaries must still be rejected. A problem with the
# final fixture must stop timing for the earlier fixtures too.
if sh "$script_dir/compare.sh" "$work/no-deep-results" "$work/no-deep-results" 2 > "$work/bad" 2>&1; then
    echo "Benchmark accepted missing search results" >&2
    exit 1
fi
grep -F 'returned unexpected paths on deep' "$work/bad"
test ! -e "$BENCH_CALLS"
