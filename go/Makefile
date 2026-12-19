# Shortcuts for the Go commands in README.md. Everything works with plain `go` too.
# Unless GOCACHE/GOMODCACHE are set, the caches live in go/.cache (gitignored), so the commands
# also run where the default ~/Library/Caches/go-build is not writable (e.g. a sandbox).
export GOCACHE ?= $(CURDIR)/.cache/build
export GOMODCACHE ?= $(CURDIR)/.cache/mod
export GOTOOLCHAIN ?= local

DAY ?= 01

.PHONY: check lint test bench-check solve bench profile bench-all cold pgo

## check: everything to run before a commit (lint, tests, benchmark agreement checks)
check: lint test bench-check

lint:
	@out=$$(gofmt -l .); if [ -n "$$out" ]; then echo "gofmt needed:"; echo "$$out"; exit 1; fi
	go vet ./...

test:
	go test ./...

## bench-check: every benchmark once (no timing): each first checks that naive, reference and best agree
bench-check:
	go test ./... -run '^$$' -bench . -benchtime 1x

## solve: every day, or some: make solve DAYS="1 7"
solve:
	go run ./cmd/solve $(DAYS)

bench:
	go test ./day$(DAY) -run '^$$' -bench . -benchmem

## profile: CPU and heap profiles of one day's benchmarks, then the top functions of each
## (written to .cache/prof/dayNN/, so parallel runs for different days do not overwrite each other)
PROF = .cache/prof/day$(DAY)
profile:
	mkdir -p $(PROF)
	go test ./day$(DAY) -run '^$$' -bench . -cpuprofile $(PROF)/cpu.prof -memprofile $(PROF)/mem.prof -o $(PROF)/day$(DAY).test
	go tool pprof -top -nodecount 15 $(PROF)/day$(DAY).test $(PROF)/cpu.prof
	go tool pprof -top -nodecount 15 -sample_index alloc_space $(PROF)/day$(DAY).test $(PROF)/mem.prof

## bench-all: every day's benchmarks one after another (record `uptime` with the numbers)
bench-all:
	uptime
	for d in 01 02 03 04 05 06 07 08 09 10 11 12; do go test ./day$$d -run '^$$' -bench . -benchmem -count $(COUNT) || exit 1; done
	uptime
COUNT ?= 1

## cold: whole-process time of every part (start-up included), see cmd/cold
cold:
	go build -o .cache/solve ./cmd/solve
	uptime
	@printf 'start-up  '; go run ./cmd/cold -runs $(RUNS) .cache/solve -part 0
	@for d in 1 2 3 4 5 6 7 8 9 10 11 12; do for p in 1 2; do \
		if [ $$d = 12 ] && [ $$p = 2 ]; then continue; fi; \
		printf 'day %2s part %s  ' $$d $$p; go run ./cmd/cold -runs $(RUNS) .cache/solve -part $$p $$d || exit 1; \
	done; done
RUNS ?= 20

## pgo: profile-guided optimisation experiment. Merges every day's CPU profile into
## .cache/merged.pgo, then benchmarks every day without and with it (one after another).
pgo:
	mkdir -p .cache/pgo
	for d in 01 02 03 04 05 06 07 08 09 10 11 12; do go test ./day$$d -run '^$$' -bench . -cpuprofile .cache/pgo/day$$d.prof -o .cache/pgo/day$$d.test >/dev/null || exit 1; done
	go tool pprof -proto .cache/pgo/day*.prof > .cache/merged.pgo
	uptime
	for d in 01 02 03 04 05 06 07 08 09 10 11 12; do \
		go test ./day$$d -run '^$$' -bench . -count $(COUNT) -pgo=off | grep Benchmark | sed 's/^/off /'; \
		go test ./day$$d -run '^$$' -bench . -count $(COUNT) -pgo=$(CURDIR)/.cache/merged.pgo | grep Benchmark | sed 's/^/pgo /'; \
	done
	uptime
