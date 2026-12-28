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
export JAVA_HOME=/opt/jdk
export PATH="/opt/jdk/bin:/opt/gradle-9.8.1/bin:/opt/swift/usr/bin:/usr/local/go/bin:$HOME/.local/share/mise/installs/ruby/$ruby_version/bin:$HOME/.cargo/bin:$PATH"
export GOTOOLCHAIN=local
export PATH="/opt/erlang/bin:/opt/elixir/bin:$PATH"
log() { echo "== $* ($(date -u +%H:%M:%S), $(uptime | sed 's/.*load/load/'))"; }

{
  log machine
  nproc; grep -m1 'model name' /proc/cpuinfo; free -g | head -2
  go version; swift --version 2>&1; java -version 2>&1; /opt/python/bin/python3 -VV; elixir --version; /opt/node/bin/node --version; ruby --yjit -v; rustc --version; "$HOME/spinel/bin/spinel" --version 2>/dev/null || git -C ~/spinel log -1 --format='spinel %h'
} > "$out/machine.log" 2>&1

# Warm, in process: each language's own harness.
(cd "$repo/rust" && log rust
  for bench in benches/day*.rs; do cargo bench --bench "$(basename "$bench" .rs)" -- --noplot; done
  log rust done) > "$out/rust.log" 2>&1
(cd "$repo/go" && log go && make bench-all COUNT=5 && log go done) > "$out/go.log" 2>&1
# Swift: the runtime libraries linked in, as Go and Rust do.
swift_flags="-c release --static-swift-stdlib"
(cd "$repo/swift" && log swift && swift build $swift_flags && .build/release/bench && log swift done) > "$out/swift.log" 2>&1
# Kotlin: every version in a process of its own, so that one cannot shape the JIT's profile of the next. The same
# sources on the JVM and as a Kotlin/Native program. The Gradle daemon must not run beside the benchmarks.
(cd "$repo/kotlin" && make build native stop) > "$out/kotlin-build.log" 2>&1
jvm=(java -cp "build/dist/*" aoc.MainKt)
native=build/bin/linuxX64/releaseExecutable/aoc.kexe
(cd "$repo/kotlin" && log kotlin && scripts/bench.sh --no-naive "${jvm[@]}" -- && log kotlin done) > "$out/kotlin.log" 2>&1
(cd "$repo/kotlin" && log kotlin-native && scripts/bench.sh --no-naive "$native" -- && log kotlin-native done) > "$out/kotlin-native.log" 2>&1
# Python: every version in a process of its own too, the same interpreter without and with its JIT.
python=/opt/python/bin/python3
(cd "$repo/python" && log python && PYTHON_JIT=0 $python -m aoc bench --no-naive && log python done) > "$out/python.log" 2>&1
(cd "$repo/python" && log python-jit && PYTHON_JIT=1 $python -m aoc bench --no-naive && log python-jit done) > "$out/python-jit.log" 2>&1
# Elixir: every version in a virtual machine of its own. The bench line says so if the JIT is off.
(cd "$repo/elixir" && make build) > "$out/elixir-build.log" 2>&1
(cd "$repo/elixir" && log elixir && scripts/bench.sh --no-naive _build/aoc -- && log elixir done) > "$out/elixir.log" 2>&1
# Elixir's parallel versions by number of cores: not for the tables, which compare single-threaded solutions.
(cd "$repo/elixir" && log elixir-parallel
  for cores in 1 4 8 32; do echo "cores $cores"
    for part in "10 2" "12 1"; do taskset -c "0-$((cores - 1))" _build/aoc bench $part parallel; done
  done
  log elixir-parallel done) > "$out/elixir-parallel.log" 2>&1
# Elm: every version in a Node of its own; the compiler's output, then the same after elm-optimize-level-2. /opt/node is not
# on the PATH of the other languages.
node="/opt/node/bin/node --stack-size=4000 --max-old-space-size=2048" # as in elm/Makefile
(cd "$repo/elm" && export PATH="/opt/node/bin:$PWD/tools/node_modules/.bin:$PATH" &&
  npm ci --prefix tools --no-audit --no-fund && make build build-o2) > "$out/elm-build.log" 2>&1
(cd "$repo/elm" && log elm && $node scripts/aoc.js bench --no-naive && log elm done) > "$out/elm.log" 2>&1
(cd "$repo/elm" && log elm-o2 && AOC_PROGRAM=build/aoc-o2.js $node scripts/aoc.js bench --no-naive && log elm-o2 done) > "$out/elm-o2.log" 2>&1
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
# The JVM's ahead-of-time cache (JDK 25): classes and profiles from one training run over all days.
(cd "$repo/kotlin" && java -XX:AOTCacheOutput=build/aoc.aot -cp "build/dist/*" aoc.MainKt solve > /dev/null 2>&1)
{
  log cold
  for day in "--startup" 1 2 3 4 5 6 7 8 9 10 11 12; do
    [ "$day" = --startup ] && label=00 || label=$(printf '%02d' "$day")
    printf 'day %s kotlin  ' "$label"; $cold sh -c "cd $repo/kotlin && java -cp 'build/dist/*' aoc.MainKt solve $day > /dev/null"
    printf 'day %s kotlinaot ' "$label"; $cold sh -c "cd $repo/kotlin && java -XX:AOTCache=build/aoc.aot -cp 'build/dist/*' aoc.MainKt solve $day > /dev/null"
    printf 'day %s kotlinnative ' "$label"; $cold sh -c "cd $repo/kotlin && $native solve $day > /dev/null"
    printf 'day %s python ' "$label"; $cold sh -c "cd $repo/python && PYTHON_JIT=0 $python -m aoc solve $day > /dev/null"
    printf 'day %s pythonjit ' "$label"; $cold sh -c "cd $repo/python && PYTHON_JIT=1 $python -m aoc solve $day > /dev/null"
    printf 'day %s elixir ' "$label"; $cold sh -c "cd $repo/elixir && _build/aoc solve $day > /dev/null"
    printf 'day %s elm ' "$label"; $cold sh -c "cd $repo/elm && $node scripts/aoc.js solve $day > /dev/null"
  done
  for day in 01 02 03 04 05 06 07 08 09 10 11 12; do
    n=$((10#$day))
    printf 'day %s rust    ' "$day"; $cold sh -c "cd $repo/rust && target/release/$day > /dev/null"
    printf 'day %s go      ' "$day"; $cold sh -c "cd $repo/go && .cache/solve $n > /dev/null"
    printf 'day %s swift   ' "$day"; $cold sh -c "cd $repo/swift && .build/release/solve $n > /dev/null"
    # RUBYOPT, not a flag: Bundler may restart the program as the version that Gemfile.lock pins, without the flags.
    printf 'day %s ruby    ' "$day"; $cold sh -c "cd $repo/ruby && RUBYOPT=--yjit ruby -rbundler/setup bin/solve $n > /dev/null"
    printf 'day %s rattle  ' "$day"; $cold sh -c "$HOME/aoc/rattle/bazel-bin/day$day/day$day < $HOME/aoc/data/inputs/$day.txt > /dev/null"
  done
  log cold done
} > "$out/cold.log" 2>&1
(cd "$repo/ruby" && log spinel-cold && SPINEL="$HOME/spinel/bin/spinel" bundle exec rake spinel:cold && log spinel-cold done) > "$out/spinel-cold.log" 2>&1
touch "$out/DONE"
