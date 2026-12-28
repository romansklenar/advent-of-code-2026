# Shortcuts for the commands in README.md. Select days with DAYS="1 7" (default: every day).
DAYS ?=
# The tools of scripts/toolchain.sh when they are there, else whatever is on PATH (CI).
TOOLCHAIN ?= $(CURDIR)/.toolchain
PYTHON ?= $(or $(wildcard $(TOOLCHAIN)/venv/bin/python),python3)

.PHONY: check lint format test bench-check solve bench

## check: everything to run before a commit
check: lint test bench-check

lint:
	$(PYTHON) -m ruff check --quiet --output-format concise .
	$(PYTHON) -m ruff format --quiet --check .
	$(PYTHON) -m mypy

format:
	$(PYTHON) -m ruff check --quiet --output-format concise --fix .
	$(PYTHON) -m ruff format --quiet .

## test: FILTER=day01 runs one day's tests
test:
	$(PYTHON) -m unittest $(if $(FILTER),tests.test_$(FILTER),discover --top-level-directory . --start-directory tests)

## bench-check: no timing, only checks that every part's versions agree
bench-check:
	$(PYTHON) -m aoc bench --check $(DAYS)

solve:
	$(PYTHON) -m aoc solve $(DAYS)

bench:
	$(PYTHON) -m aoc bench $(DAYS)
