#!/bin/sh
set -eu

if [ "$#" -lt 2 ] || [ "$#" -gt 4 ]; then
    echo "Usage: $0 BASELINE_FD CANDIDATE_FD [RUNS [THREADS]]" >&2
    exit 2
fi
positive_integer() {
    case "$1" in ''|*[!0-9]*) return 1 ;; esac
    case "$1" in *[1-9]*) return 0 ;; *) return 1 ;; esac
}

runs=${3-10}
threads=${4-1}
positive_integer "$runs" || { echo "RUNS must be a positive integer" >&2; exit 2; }
positive_integer "$threads" || { echo "THREADS must be a positive integer" >&2; exit 2; }
for binary in "$1" "$2"; do
    if [ ! -f "$binary" ] || [ ! -x "$binary" ]; then
        printf 'Not an executable file: %s\n' "$binary" >&2
        exit 2
    fi
done
command -v hyperfine >/dev/null || {
    echo "Install Hyperfine before running this benchmark." >&2
    exit 2
}

script_dir=$(CDPATH= cd "$(dirname "$0")" && pwd)
workspace=$(mktemp -d)
trap 'rm -rf "$workspace"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
case "$1" in /*) baseline=$1 ;; *) baseline=$PWD/$1 ;; esac
case "$2" in /*) candidate=$2 ;; *) candidate=$PWD/$2 ;; esac
ln -s "$baseline" "$workspace/baseline"
ln -s "$candidate" "$workspace/candidate"
rustc --edition=2024 -O "$script_dir/fixture.rs" -o "$workspace/fixture"
cd "$workspace"

for profile in mixed wide deep; do
    ./fixture "$profile" "$profile"

    # Check both exit statuses before sorting away traversal order differences.
    # Fixture paths contain no embedded newlines.
    ./baseline --no-ignore --threads="$threads" --type=file . "$profile" > baseline.paths
    ./candidate --no-ignore --threads="$threads" --type=file . "$profile" > candidate.paths
    find "$profile" -type f > expected.paths
    LC_ALL=C sort expected.paths > expected.sorted
    for binary in baseline candidate; do
        LC_ALL=C sort "$binary.paths" > "$binary.sorted"
        if ! diff -u expected.sorted "$binary.sorted"; then
            printf '%s returned unexpected paths on %s; not benchmarking.\n' "$binary" "$profile" >&2
            exit 1
        fi
    done
done

for profile in mixed wide deep; do
    baseline_command="./baseline --no-ignore --threads=$threads --type=file . $profile"
    candidate_command="./candidate --no-ignore --threads=$threads --type=file . $profile"
    for output in null pipe file; do
        printf '\n%s fixture, %s output, %s thread(s)\n' "$profile" "$output" "$threads"
        sink=$output
        if [ "$output" = file ]; then
            # Keep output on the fixture filesystem and outside the traversal.
            sink=./benchmark-output.txt
        fi
        hyperfine --shell=none --warmup 2 --runs "$runs" --output "$sink" \
            "$baseline_command" "$candidate_command"
    done
done
