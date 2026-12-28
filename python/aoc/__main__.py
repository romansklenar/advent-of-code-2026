import sys
from time import perf_counter
from typing import NoReturn

from aoc import data
from aoc.puzzle import DAY_NUMBERS, Day, describe, load_day

USAGE = """usage: python -m aoc
  solve [day ...]                     answers on the real input, checked against the accepted ones
  solve --startup                     nothing: the start-up alone, for cold measurements
  bench [--no-naive] [day ...]        the warm time of every version, each in a process of its own
  bench --check [day ...]             no timing: only checks that the versions agree
  bench --one <day> <part> <version>  the warm time of one version, in this process"""


def main(arguments: list[str]) -> bool:
    match arguments:
        case ["solve", "--startup"]:
            return True
        case ["solve", *numbers]:
            return solve(select_days(numbers))
        case ["bench", *rest]:
            # Imported here: `solve` must not pay for it in the cold measurements.
            from aoc import bench

            match rest:
                case ["--one", number, part, version]:
                    return measure_one(number, part, version)
                case ["--check", *numbers]:
                    return bench.check(select_days(numbers))
                case ["--no-naive", *numbers]:
                    return bench.run(select_days(numbers), naive=False)
                case numbers:
                    return bench.run(select_days(numbers))
    usage()


def solve(days: list[Day]) -> bool:
    """Prints each part's answer, whether it is the accepted one, and the time of this first call."""
    succeeded = True
    for day in days:
        text = data.real_input(day.number)
        if text is None:
            print(f"day {day.number}: the input is missing")
            continue
        for number, part in enumerate(day.parts, 1):
            start = perf_counter()
            outcome = part.reference.outcome(text)
            milliseconds = (perf_counter() - start) * 1000
            accepted = data.accepted_answer(day.number, number)
            if not isinstance(outcome, str):
                status = f"✗ {describe(outcome)}"
            elif accepted is None:
                status = f"{outcome}  (no accepted answer)"
            else:
                status = f"{outcome}  {'✓ accepted' if outcome == accepted else '✗ not the accepted answer'}"
            succeeded = succeeded and isinstance(outcome, str) and accepted in (outcome, None)
            print(f"day {day.number} part {number}: {status}  ({milliseconds:.2f} ms)")
    return succeeded


def measure_one(number: str, part: str, version_name: str) -> bool:
    from aoc import bench

    [day] = select_days([number])
    for part_number, candidate in enumerate(day.parts, 1):
        for version in candidate.versions:
            if (str(part_number), version.name) == (part, version_name):
                time = bench.measure(version, day.bench_input(candidate))
                print(f"day {number} part {part} {version_name}: {time}")
                return True
    usage()


def select_days(numbers: list[str]) -> list[Day]:
    """The days with these numbers, or all of them; a day that does not exist is an error."""
    known = {str(number): number for number in DAY_NUMBERS}
    if any(number not in known for number in numbers):
        usage()
    return [load_day(known[number]) for number in numbers or known]


def usage() -> NoReturn:
    print(USAGE)
    sys.exit(2)


if __name__ == "__main__":
    sys.exit(0 if main(sys.argv[1:]) else 1)
