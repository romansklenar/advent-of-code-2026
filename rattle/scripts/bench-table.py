#!/usr/bin/env python3
"""Turns the raw logs of scripts/bench-vm.sh (downloaded into a folder) into the Markdown tables of
docs/benchmarks.md: warm time per call with the same algorithm (each port's reference), the same
with each port's best variant where it has one, and whole-process time per day.
Prints only times, never answers (the Ruby logs contain answers; they are ignored here).

    scripts/bench-table.py out/bench
"""
import re
import statistics
import sys
from pathlib import Path

logs = Path(sys.argv[1])
UNITS = {"ns": 1e-3, "µs": 1.0, "μs": 1.0, "us": 1.0, "ms": 1e3, "s": 1e6}


def us(value, unit):
    return float(value) * UNITS[unit]


warm = {}  # (day, part) -> {language: microseconds}, the reference algorithm
best = {}  # the same for each port's best variant, where it has one


def put(day, part, lang, value, table=None):
    (warm if table is None else table).setdefault((day, part), {})[lang] = value


# Rust: criterion, "dayNN/part_one  time: [lo mid hi]" (the name may stand on the line before).
name = None
for line in (logs / "rust.log").read_text().splitlines():
    m = re.match(r"^(day\d\d(?:_part2|_full)?/\S+)", line)
    if m:
        name = m.group(1)
    t = re.search(r"time:\s+\[\S+ \S+ (\S+) (\S+) \S+ \S+\]", line)
    if t and name:
        day = int(name[3:5])
        func = name.split("/")[1].replace(" ", "")
        if func in ("part_one", "part_two"):
            put(day, 1 if func == "part_one" else 2, "Rust", us(t.group(1), t.group(2)))
        elif func in ("part_one_best", "part_two_best", "best::part_one_best", "best::part_two_best"):
            put(day, 1 if "one" in func else 2, "Rust", us(t.group(1), t.group(2)), best)
        name = None

# Go: go test -bench -count 5, the median of the optimised version (day 11 part one: simulation).
day = None
runs = {}
best_runs = {}
for line in (logs / "go.log").read_text().splitlines():
    m = re.match(r"^pkg: .*/day(\d\d)$", line)
    if m:
        day = int(m.group(1))
    m = re.match(r"^BenchmarkPart(One|Two)/(optimised|simulation)-\d+\s+\d+\s+([\d.]+) ns/op", line)
    if m and day:
        runs.setdefault((day, 1 if m.group(1) == "One" else 2), []).append(float(m.group(3)) / 1000)
    m = re.match(r"^BenchmarkPart(One|Two)/best-\d+\s+\d+\s+([\d.]+) ns/op", line)
    if m and day:
        best_runs.setdefault((day, 1 if m.group(1) == "One" else 2), []).append(float(m.group(2)) / 1000)
for key, values in runs.items():
    put(*key, "Go", statistics.median(values))
for key, values in best_runs.items():
    put(*key, "Go", statistics.median(values), best)

# Swift: its own bench command, "day N part P reference: 80.53 µs" (or "best").
for line in (logs / "swift.log").read_text().splitlines():
    m = re.match(r"^day (\d+) part (\d) (reference|best): ([\d.]+) (ns|µs|ms)$", line)
    if m:
        put(int(m.group(1)), int(m.group(2)), "Swift", us(m.group(4), m.group(5)),
            best if m.group(3) == "best" else None)

# Kotlin (on the JVM and as a native program), Python (without and with its JIT), Elixir and Elm (as compiled,
# and after elm-optimize-level-2): their own bench commands, one process per version.
for log, lang in (("kotlin.log", "Kotlin/JVM"), ("kotlin-native.log", "Kotlin/Native"),
                  ("python.log", "Python"), ("python-jit.log", "Python + JIT"), ("elixir.log", "Elixir"),
                  ("elm.log", "Elm"), ("elm-o2.log", "Elm + O2")):
    for line in (logs / log).read_text().splitlines():
        m = re.match(r"^day (\d+) part (\d) (reference|best): ([\d.]+) (ns|µs|ms|s)  \((.*)\)$", line)
        if m:
            put(int(m.group(1)), int(m.group(2)), lang, us(m.group(4), m.group(5)),
                best if m.group(3) == "best" else None)
            if "NOT STEADY" in m.group(6):
                print(f"note: {lang} day {m.group(1)} part {m.group(2)} {m.group(3)} did not become steady")

# Ruby: benchmark-ips with YJIT, "part N optimised ... (428.51 μs/i)" for the reference and
# "part N best ..." for a best twin.
day = None
for line in (logs / "ruby.log").read_text().splitlines():
    m = re.search(r"bench/day(\d\d)\.rb", line)
    if m:
        day = int(m.group(1))
    m = re.match(r"^\s+part (\d) (\S+)\s+.*\(\s*([\d.]+) (ns|μs|ms|s)/i\)", line)
    if m and day and m.group(2) == "optimised":
        put(day, int(m.group(1)), "Ruby + YJIT", us(m.group(3), m.group(4)))
    if m and day and m.group(2) == "best":
        put(day, int(m.group(1)), "Ruby + YJIT", us(m.group(3), m.group(4)), best)

# Spinel: its own table, "| d | p optimised | cruby | spinel | ratio |".
for line in (logs / "spinel.log").read_text().splitlines():
    m = re.match(r"^\| (\d+) \| (\d) optimised \| ([\d.]+) (us|ms|s) \| ([\d.]+) (us|ms|s) \|", line)
    if m:
        put(int(m.group(1)), int(m.group(2)), "Spinel", us(m.group(5), m.group(6)))
    m = re.match(r"^\| (\d+) \| (\d) best \| ([\d.]+) (us|ms|s) \| ([\d.]+) (us|ms|s) \|", line)
    if m:
        put(int(m.group(1)), int(m.group(2)), "Spinel", us(m.group(5), m.group(6)), best)

# Rattle: dayNN --bench, "NN P bench <ns> ns/op".
for line in (logs / "rattle.log").read_text().splitlines():
    m = re.match(r"^(\d\d) (\d) bench (\d+) ns/op", line)
    if m:
        put(int(m.group(1)), int(m.group(2)), "Rattle", int(m.group(3)) / 1000)

LANGS = ["Rust", "Go", "Swift", "Kotlin/JVM", "Kotlin/Native", "Rattle", "Spinel", "Ruby + YJIT",
         "Python", "Python + JIT", "Elixir", "Elm", "Elm + O2"]


def fmt(value):
    if value is None:
        return "–"
    if value >= 1000:
        return f"{value / 1000:.2f} ms"
    if value >= 1:
        return f"{value:.1f} µs"
    return f"{value * 1000:.0f} ns"


def table(rows):
    print("| Day | Part | " + " | ".join(LANGS) + " | Rattle / Rust |")
    print("|---|---|" + "---|" * (len(LANGS) + 1))
    totals = dict.fromkeys(LANGS, 0.0)
    for (day, part) in sorted(rows):
        row = rows[(day, part)]
        for lang in LANGS:
            totals[lang] += row.get(lang, 0.0)
        ratio = f"{row['Rattle'] / row['Rust']:.1f}×" if "Rattle" in row and "Rust" in row else "–"
        print(f"| {day} | {part} | " + " | ".join(fmt(row.get(lang)) for lang in LANGS) + f" | {ratio} |")
    print("| **all** | | " + " | ".join(f"**{fmt(totals[lang])}**" for lang in LANGS)
          + f" | {totals['Rattle'] / totals['Rust']:.1f}× |")


print("### Same algorithm (the references)\n")
table(warm)
# Best per language: a port's best variant where it has one, else its reference.
merged = {key: {**warm.get(key, {}), **best.get(key, {})} for key in set(warm) | set(best)}
print("\n### Best per language (best variant, else the reference)\n")
table(merged)
print()

# Cold: whole process for a whole day, median of 21 runs.
cold = {}
for line in (logs / "cold.log").read_text().splitlines():
    m = re.match(r"^day (\d\d) (\w+)\s+median ([\d.]+) ms", line)
    if m:
        cold.setdefault(int(m.group(1)), {})[m.group(2)] = float(m.group(3))
print()
order = [("rust", "Rust"), ("go", "Go"), ("swift", "Swift"), ("kotlin", "Kotlin/JVM"),
         ("kotlinaot", "JVM + AOT cache"), ("kotlinnative", "Kotlin/Native"), ("rattle", "Rattle"), ("ruby", "Ruby + YJIT"),
         ("python", "Python"), ("pythonjit", "Python + JIT"), ("elixir", "Elixir"), ("elm", "Elm")]
print("| Day | " + " | ".join(label for _, label in order) + " |")
print("|---|" + "---|" * len(order))
for day in sorted(cold):
    print(f"| {day or 'start-up only'} | " + " | ".join(
        f"{cold[day][key]:.2f} ms" if key in cold[day] else "–" for key, _ in order) + " |")
