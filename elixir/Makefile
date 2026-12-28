# Shortcuts for the commands in README.md. Select days with DAYS="1 7" (default: every day).
DAYS ?=
# The tools of scripts/toolchain.sh when they are there, else whatever is on PATH (CI).
TOOLCHAIN ?= $(CURDIR)/.toolchain
ifneq ($(wildcard $(TOOLCHAIN)/elixir),)
export PATH := $(TOOLCHAIN)/erlang/bin:$(TOOLCHAIN)/elixir/bin:$(PATH)
export MIX_HOME := $(TOOLCHAIN)/mix
export HEX_HOME := $(TOOLCHAIN)/hex
endif
# Mix guards _build with a lock that needs a local port, which the Bash sandbox forbids.
export MIX_OS_CONCURRENCY_LOCK := 0
# Through env, as the make of macOS looks up simple commands in its own PATH, not in the one above.
MIX := env mix
RUN := env _build/aoc

.PHONY: check lint format build test bench-check solve bench

## check: everything to run before a commit
check: lint test bench-check

lint:
	$(MIX) format --check-formatted
	$(MIX) compile --warnings-as-errors

format:
	$(MIX) format

## build: one file with the program and Elixir itself; it needs only Erlang to run
build:
	@env MIX_ENV=prod mix escript.build > /dev/null

## test: FILTER=day01 runs one day's tests
test:
	$(MIX) test --warnings-as-errors $(if $(FILTER),test/aoc/$(FILTER)_test.exs)

## bench-check: no timing, only checks that every part's versions agree
bench-check: build
	$(RUN) bench --check $(DAYS)

solve: build
	$(RUN) solve $(DAYS)

bench: build
	scripts/bench.sh $(RUN) -- $(DAYS)
