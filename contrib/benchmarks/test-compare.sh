#!/bin/sh
set -eu

script_dir=$(CDPATH= cd "$(dirname "$0")" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/bin"

# Simulate fd using find; simulate Hyperfine by tracking whether timing starts.
cat > "$work/fd" <<'SH'
#!/bin/sh
printf "%s\n" "$2" >> "$FD_CALLS"
find "$5" -type f
SH
cat > "$work/no-deep-results" <<'SH'
#!/bin/sh
[ "$5" = deep ] || find "$5" -type f
SH
cat > "$work/bin/hyperfine" <<'SH'
#!/bin/sh
while [ "$#" -gt 1 ]; do
    if [ "$1" = --output ]; then
        printf '%s\n' "$2" >> "$BENCH_CALLS"
        shift 2
        printf "%s\n" "$@" >> "$TIMED_COMMANDS"
        exit 0
    fi
    shift
done
exit 1
SH
chmod +x "$work/fd" "$work/no-deep-results" "$work/bin/hyperfine"

export PATH="$work/bin:$PATH"
export BENCH_CALLS="$work/hyperfine.calls"
export FD_CALLS="$work/fd.calls"
export TIMED_COMMANDS="$work/timed.commands"
sh "$script_dir/compare.sh" "$work/fd" "$work/fd" 2 > "$work/ok"
test "$(wc -l < "$BENCH_CALLS")" -eq 9
for sink in null pipe ./benchmark-output.txt; do
    test "$(grep -Fxc "$sink" "$BENCH_CALLS")" -eq 3
done
test "$(grep -Fxc -- '--threads=1' "$FD_CALLS")" -eq 6
test "$(grep -Fc -- ' --threads=1 ' "$TIMED_COMMANDS")" -eq 18
rm "$BENCH_CALLS" "$FD_CALLS" "$TIMED_COMMANDS"

sh "$script_dir/compare.sh" "$work/fd" "$work/fd" 2 4 > "$work/parallel"
test "$(grep -Fxc -- '--threads=4' "$FD_CALLS")" -eq 6
test "$(grep -Fc -- ' --threads=4 ' "$TIMED_COMMANDS")" -eq 18
rm "$BENCH_CALLS" "$FD_CALLS" "$TIMED_COMMANDS"

if sh "$script_dir/compare.sh" "$work/fd" "$work/fd" 2 00 > "$work/invalid" 2>&1; then
    echo "Benchmark accepted a zero thread count" >&2
    exit 1
fi
grep -F 'THREADS must be a positive integer' "$work/invalid"
test ! -e "$FD_CALLS"
test ! -e "$BENCH_CALLS"

# Two matching but wrong binaries must still be rejected. A problem with the
# final fixture must stop timing for the earlier fixtures too.
if sh "$script_dir/compare.sh" "$work/no-deep-results" "$work/no-deep-results" 2 > "$work/bad" 2>&1; then
    echo "Benchmark accepted missing search results" >&2
    exit 1
fi
grep -F 'returned unexpected paths on deep' "$work/bad"
test ! -e "$BENCH_CALLS"
