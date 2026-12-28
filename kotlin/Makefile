# Shortcuts for the commands in README.md. Select days with DAYS="1 7" (default: every day).
DAYS ?=
# The tools of scripts/toolchain.sh when they are there, else whatever is on PATH (CI).
TOOLCHAIN ?= $(CURDIR)/.toolchain
ifneq ($(wildcard $(TOOLCHAIN)/java),)
export JAVA_HOME := $(TOOLCHAIN)/java
export GRADLE_USER_HOME := $(TOOLCHAIN)/gradle-home
export PATH := $(TOOLCHAIN)/java/bin:$(wildcard $(TOOLCHAIN)/gradle/*/bin):$(wildcard $(TOOLCHAIN)/ktlint/*/bin):$(PATH)
endif
# Through env, as the make of macOS looks up simple commands in its own PATH, not in the one above.
GRADLE := env gradle --console=plain --quiet
RUN := java -cp "build/dist/*" aoc.MainKt

.PHONY: check lint format build native test bench-check solve bench stop

## check: everything to run before a commit
check: lint test bench-check

lint:
	ktlint --relative "src/**/*.kt" "*.kts"

format:
	ktlint --relative --format "src/**/*.kt" "*.kts"

## build: also checks that the solutions use nothing but the common standard library
build:
	$(GRADLE) dist

## native: the same sources as a Kotlin/Native program for x86-64 Linux (a large download)
native:
	$(GRADLE) -Pnative linkReleaseExecutableLinuxX64

## test: FILTER=Day01Test runs one day's tests
test:
	$(GRADLE) compileCommonMainKotlinMetadata jvmTest $(if $(FILTER),--tests 'aoc.*$(FILTER)')

## bench-check: no timing, only checks that every part's versions agree
bench-check: build
	$(RUN) bench --check $(DAYS)

solve: build
	$(RUN) solve $(DAYS)

bench: build
	scripts/bench.sh $(RUN) -- $(DAYS)

## stop: ends the Gradle daemon, which otherwise waits ten minutes for the next build
stop:
	env gradle --stop
