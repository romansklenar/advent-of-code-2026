# Shortcuts for the commands in README.md. Select days with DAYS="1 7" (default: every day).
DAYS ?=
# The tools of scripts/toolchain.sh when they are there, else whatever is on PATH (CI).
TOOLCHAIN ?= $(CURDIR)/.toolchain
ifneq ($(wildcard $(TOOLCHAIN)/node),)
export PATH := $(TOOLCHAIN)/node/bin:$(TOOLCHAIN)/tools/node_modules/.bin:$(PATH)
export ELM_HOME := $(TOOLCHAIN)/elm-home
endif
# Set explicitly, so that a deep recursion or a large search ends alike on every machine. More than about 8 MB of stack
# would crash Node instead of raising an error: the system gives the main thread no more.
LIMITS := --stack-size=4000 --max-old-space-size=2048
# Through env, as the make of macOS looks up simple commands in its own PATH, not in the one above.
AOC := env node $(LIMITS) scripts/aoc.js

.PHONY: check lint format build build-o2 build-tests test bench-check solve bench

## check: everything to run before a commit
check: lint test bench-check

lint:
	env elm-format --validate src tests > /dev/null || { env elm-format --validate src tests; exit 1; }

format:
	env elm-format --yes src tests

# The compiler's own output is hidden unless it fails. It writes no file when nothing changed.
build:
	@env elm make src/Main.elm --optimize --output=build/aoc.js > build.log 2>&1 || { cat build.log; rm -f build.log; exit 1; }; rm -f build.log

## build-o2: the same sources with elm-optimize-level-2; run them with AOC_PROGRAM=build/aoc-o2.js
build-o2:
	env elm-optimize-level-2 src/Main.elm --output=build/aoc-o2.js

build-tests:
	@cd tests && env elm make Runner.elm --optimize --output=../build/tests.js > ../tests.log 2>&1 || { cat ../tests.log; rm -f ../tests.log; exit 1; }; rm -f ../tests.log

## test: FILTER=day01 runs one day's tests
test: build build-tests
	$(AOC) test $(FILTER)

## bench-check: no timing, only checks that every part's versions agree
bench-check: build
	$(AOC) bench --check $(DAYS)

solve: build
	$(AOC) solve $(DAYS)

bench: build
	$(AOC) bench $(DAYS)
