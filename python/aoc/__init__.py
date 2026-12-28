"""Advent of Code 2026 in Python, with nothing but the standard library."""

import sys

if sys.version_info < (3, 15):  # noqa: UP036 - says so before a new syntax fails
    raise SystemExit(f"needs Python 3.15, not {sys.version.split()[0]}: run scripts/toolchain.sh")

# Integers are exact here, of any length. By default Python refuses to read or print more than 4300 digits.
sys.set_int_max_str_digits(0)
