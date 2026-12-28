#!/usr/bin/env bash
# Runs ON the benchmark VM, from a copy of the whole repo in ~/bench (no answers, no puzzles):
# every language's own warm benchmarks, one language after another, then the same whole-process
# ("cold") measurement for all of them. Raw logs go to ~/bench-results/, each with `uptime`.
# Needs scripts/bench-setup.sh (toolchains) and the Rattle build from scripts/check.sh.
set -uo pipefail
repo=~/bench
out=~/bench-results
mkdir -p "$out"
# The Ruby that ruby/.ruby-version pins (an image built before it may lack it).
ruby_version=$(cat "$repo/ruby/.ruby-version")
[ -x ~/.local/share/mise/installs/ruby/$ruby_version/bin/ruby ] || ~/.local/bin/mise install "ruby@$ruby_version"
export PATH="/opt/swift/usr/bin:/usr/local/go/bin:$HOME/.local/share/mise/installs/ruby/$ruby_version/bin:$HOME/.cargo/bin:$PATH"
export GOTOOLCHAIN=local
log() { echo "== $* ($(date -u +%H:%M:%S), $(uptime | sed 's/.*load/load/'))"; }

{
  log machine
  nproc; grep -m1 'model name' /proc/cpuinfo; free -g | head -2
  go version; swift --version 2>&1; ruby --yjit -v; rustc --version; "$HOME/spinel/bin/spinel" --version 2>/dev/null || git -C ~/spinel log -1 --format='spinel %h'
} > "$out/machine.log" 2>&1

# Warm, in process: each language's own harness.
(cd "$repo/rust" && log rust
  for bench in benches/day*.rs; do cargo bench --bench "$(basename "$bench" .rs)" -- --noplot; done
  log rust done) > "$out/rust.log" 2>&1
(cd "$repo/go" && log go && make bench-all COUNT=5 && log go done) > "$out/go.log" 2>&1
# Swift: the runtime libraries linked in, as Go and Rust do.
swift_flags="-c release --static-swift-stdlib"
(cd "$repo/swift" && log swift && swift build $swift_flags && .build/release/bench && log swift done) > "$out/swift.log" 2>&1
(cd "$repo/ruby" && log ruby && bundle exec rake bench && log ruby done) > "$out/ruby.log" 2>&1
(cd "$repo/ruby" && log spinel && SPINEL="$HOME/spinel/bin/spinel" bundle exec rake spinel:bench && log spinel done) > "$out/spinel.log" 2>&1
(cd ~/aoc/rattle && log rattle
  for d in 01 02 03 04 05 06 07 08 09 10 11 12; do bazel-bin/day$d/day$d --bench < ~/aoc/data/inputs/$d.txt; done
  log rattle done) > "$out/rattle.log" 2>&1

# Cold: the whole process for a whole day (every part), start-up included, the same way for all.
(cd "$repo/rust" && cargo build --release --bins -q)
(cd "$repo/go" && go build -o .cache/solve ./cmd/solve)
(cd "$repo/go" && go build -o .cache/cold ./cmd/cold)
cold="$repo/go/.cache/cold -runs 21"
{
  log cold
  for day in 01 02 03 04 05 06 07 08 09 10 11 12; do
    n=$((10#$day))
    printf 'day %s rust    ' "$day"; $cold sh -c "cd $repo/rust && target/release/$day > /dev/null"
    printf 'day %s go      ' "$day"; $cold sh -c "cd $repo/go && .cache/solve $n > /dev/null"
    printf 'day %s swift   ' "$day"; $cold sh -c "cd $repo/swift && .build/release/solve $n > /dev/null"
    printf 'day %s ruby    ' "$day"; $cold sh -c "cd $repo/ruby && ruby --yjit -rbundler/setup bin/solve $n > /dev/null"
    printf 'day %s rattle  ' "$day"; $cold sh -c "$HOME/aoc/rattle/bazel-bin/day$day/day$day < $HOME/aoc/data/inputs/$day.txt > /dev/null"
  done
  log cold done
} > "$out/cold.log" 2>&1
(cd "$repo/ruby" && log spinel-cold && SPINEL="$HOME/spinel/bin/spinel" bundle exec rake spinel:cold && log spinel-cold done) > "$out/spinel-cold.log" 2>&1
touch "$out/DONE"
