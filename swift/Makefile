# Shortcuts for the commands in README.md. Select days with DAYS="1 7" (default: every day).
SWIFT ?= swift
DAYS ?=
# Apple's Command Line Tools (without Xcode) ship the Swift Testing macros where SwiftPM does not look.
PLUGINS := $(wildcard /Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing)
# Optimised tests (the naive versions are far too slow in a debug build), in their own build directory
# because -enable-testing changes the build.
TESTFLAGS := -c release -Xswiftc -enable-testing --scratch-path .build/test \
	$(if $(PLUGINS),-Xswiftc -plugin-path -Xswiftc $(PLUGINS))
SOURCES := Package.swift Sources Tests

.PHONY: check lint format test build bench-check solve bench

## check: everything to run before a commit
check: lint test bench-check

lint:
	$(SWIFT) format lint --strict --recursive $(SOURCES)

format:
	$(SWIFT) format --in-place --recursive $(SOURCES)

## test: FILTER=Day01 runs one day's tests
test:
	$(SWIFT) test $(TESTFLAGS) $(if $(FILTER),--filter $(FILTER))

build:
	$(SWIFT) build -c release

## bench-check: no timing, only checks that every part's versions agree
bench-check: build
	.build/release/bench --check $(DAYS)

solve: build
	.build/release/solve $(DAYS)

bench: build
	uptime
	.build/release/bench $(DAYS)
	uptime
