"""Warm benchmarks: the time of one call in a running process, for every version of every part."""

import math
import os
import subprocess
import sys
from collections.abc import Iterable
from statistics import median
from time import perf_counter, process_time

from aoc import data
from aoc.errors import Unsupported
from aoc.puzzle import Day, Version, describe, same

SAMPLE = 0.010
WARM_UP_ROUND = 0.5
WARM_UP_LIMIT = 20.0
# So many rounds in a row must take the same time, give or take STEADY.
STEADY_ROUNDS = 5
STEADY = 0.03


def check(days: Iterable[Day]) -> bool:
    """No timing: every version gives the same outcome, an answer; only an example may also lack one."""
    succeeded = True
    for day in days:
        for number, part in enumerate(day.parts, 1):
            outcomes = part.outcomes(day.bench_input(part))
            first = next(iter(outcomes.values()))
            answered = isinstance(first, str) or data.real_input(day.number) is None
            if answered and all(same(first, outcome) for outcome in outcomes.values()):
                refusal = " (naive refuses)" if len(outcomes) < len(part.versions) else ""
                print(f"day {day.number} part {number}: {' == '.join(outcomes)}{refusal}")
            else:
                print(f"day {day.number} part {number}: ✗ the versions disagree or fail")
                succeeded = False
    return succeeded


def run(days: Iterable[Day], *, naive: bool = True) -> bool:
    """Every version in a process of its own, one after another, so that none warms up or slows down the next."""
    print(f"load average {os.getloadavg()[0]:.2f}", flush=True)
    succeeded = True
    for day in days:
        for number, part in enumerate(day.parts, 1):
            for version in part.versions:
                if naive or version.name != "naive":
                    one = [str(day.number), str(number), version.name]
                    process = subprocess.run([sys.executable, "-m", "aoc", "bench", "--one", *one], check=False)
                    succeeded = succeeded and process.returncode == 0
    print(f"load average {os.getloadavg()[0]:.2f}")
    return succeeded


def measure(version: Version, text: str) -> str:
    """The median of 21 samples of at least 10 ms (5 samples for calls over 100 ms).

    CPython specialises hot bytecode while it runs, and its JIT compiles it, so the call first repeats in rounds
    of half a second until five rounds in a row agree within 3 %, for 20 s at most. The garbage collector stays
    on, as in a real program.
    """
    start = perf_counter()
    outcome = version.outcome(text)
    first_call = perf_counter() - start
    if version.name == "naive" and isinstance(outcome, Unsupported):
        return "refuses this input"
    if not isinstance(outcome, str):
        raise SystemExit(f"{version.name} has no answer to measure: {describe(outcome)}")

    rounds: list[float] = []
    steady = False
    while not rounds or (not steady and perf_counter() - start < WARM_UP_LIMIT):
        rounds.append(_mean_over(WARM_UP_ROUND, version, text))
        last = rounds[-STEADY_ROUNDS:]
        steady = len(last) == STEADY_ROUNDS and max(last) <= min(last) * (1 + STEADY)
    warm_up = perf_counter() - start

    calls = math.ceil(SAMPLE * 1.2 / rounds[-1])
    count = 5 if rounds[-1] > SAMPLE * 10 else 21
    processor, elapsed = process_time(), perf_counter()
    samples = [_time_of(calls, version, text) / calls for _ in range(count)]
    load = (process_time() - processor) / (perf_counter() - elapsed)
    details = [
        f"first call {format_time(first_call)}",
        f"warm-up {warm_up:.1f} s" + ("" if steady else ", NOT STEADY"),
        f"processor {load:.2f}×",
        f"JIT {'on' if sys._jit.is_enabled() else 'off'}",
    ]
    return f"{format_time(median(samples))}  ({', '.join(details)})"


def _mean_over(duration: float, version: Version, text: str) -> float:
    start = perf_counter()
    calls = 0
    while (elapsed := perf_counter() - start) < duration:
        version.outcome(text)
        calls += 1
    return elapsed / calls


def _time_of(calls: int, version: Version, text: str) -> float:
    start = perf_counter()
    for _ in range(calls):
        version.outcome(text)
    return perf_counter() - start


def format_time(seconds: float) -> str:
    if seconds < 1e-6:
        return f"{seconds * 1e9:.0f} ns"
    if seconds < 1e-3:
        return f"{seconds * 1e6:.2f} µs"
    return f"{seconds * 1e3:.2f} ms"
