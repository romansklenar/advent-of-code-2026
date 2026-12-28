"""Day 11: Sprawling Warehouse. Runs a program for a one-register machine (part one) and counts the starts from
which it ends at the item number (part two).
"""

from typing import NamedTuple

from aoc.errors import Malformed, Unsupported
from aoc.puzzle import Day, Part
from aoc.text import lines_of_words, to_number

_ITEM = 2026

type _Pairs = list[tuple[int, int]]


class _Instruction(NamedTuple):
    """`acc = number - acc` if it mirrors, else `acc = acc + number`."""

    mirrors: bool
    number: int
    relation: str = ""  # "<" or ">"; empty when the instruction always runs
    limit: int = 0


def part_two_naive(text: str, max_ranges: int = 200_000) -> int:
    """Goes backwards: which values does the rest of the program turn into the item number? They are kept as sorted
    ranges `(low, high)` with gaps between them. An instruction can double their number, hence the limit."""
    ranges = [(_ITEM, _ITEM)]
    for mirrors, number, relation, limit in reversed(_parse(text)):
        before = []
        for low, high in ranges:
            # The values that the instruction, if it runs, brings into the range; the range itself, if it does not.
            first, last = (number - high, number - low) if mirrors else (low - number, high - number)
            match relation:
                case "<":
                    before += [(first, min(last, limit - 1)), (max(low, limit), high)]
                case ">":
                    before += [(max(first, limit + 1), last), (low, min(high, limit))]
                case _:
                    before.append((first, last))
        ranges = _joined(before)
        if len(ranges) > max_ranges:
            raise Unsupported(f"more than {max_ranges} ranges of starts")
    return sum(high - low + 1 for low, high in ranges)


def part_one(text: str) -> int:
    acc = _ITEM
    for mirrors, number, relation, limit in _parse(text):
        if not relation or (acc < limit if relation == "<" else acc > limit):
            acc = number - acc if mirrors else acc + number
    return acc


def part_two(text: str) -> int:
    """Follows how many starts reach each value, not which ones: a step function, kept as an unsorted list of
    changes `(at, by)`, "from the value `at` upwards, `by` more starts"."""
    program = _parse(text)
    # No instruction changes the distance from 0 by more than its number, so no start farther away can end at the item.
    reach = _ITEM + sum(abs(instruction.number) for instruction in program)
    changes = [(-reach, 1), (reach + 1, -1)]
    for mirrors, number, relation, limit in program:
        moving, resting = _split(changes, relation, limit)
        # In a mirror a rise between at - 1 and at becomes a drop between number - at and the value after it.
        changes = resting + [(number - at + 1, -by) if mirrors else (at + number, by) for at, by in moving]
    return sum(by for at, by in changes if at <= _ITEM)


def _joined(ranges: _Pairs) -> _Pairs:
    """Sorts the ranges, which never overlap, drops the empty ones and joins those without a gap between them."""
    joined: _Pairs = []
    for low, high in sorted(ranges):
        if low > high:
            continue
        if joined and low <= joined[-1][1] + 1:
            joined[-1] = (joined[-1][0], high)
        else:
            joined.append((low, high))
    return joined


def _split(changes: _Pairs, relation: str, limit: int) -> tuple[_Pairs, _Pairs]:
    """The changes among the values for which the condition holds, and among the others."""
    if not relation:
        return changes, []
    cut = limit if relation == "<" else limit + 1
    below = [change for change in changes if change[0] < cut]
    above = [change for change in changes if change[0] >= cut]
    # Each side must be a step function of its own: the lower one drops to 0 at the cut, the upper one rises from 0.
    if starts := sum(by for _, by in below):
        below.append((cut, -starts))
        above.append((cut, starts))
    return (below, above) if relation == "<" else (above, below)


def _parse(text: str) -> list[_Instruction]:
    return [_parse_instruction(line) for line in lines_of_words(text)]


def _parse_instruction(line: list[str]) -> _Instruction:
    match line:
        case ["acc", "=", "acc", "+", number, *condition]:
            mirrors = False
        case ["acc", "=", number, "-", "acc", *condition]:
            mirrors = True
        case _:
            raise Malformed(f"not an instruction: {' '.join(line)[:60]!r}")
    match condition:
        case []:
            return _Instruction(mirrors, to_number(number))
        case ["if", "acc", "<" | ">" as relation, limit]:
            return _Instruction(mirrors, to_number(number), relation, to_number(limit))
        case _:
            raise Malformed(f"not a condition: {' '.join(condition)[:60]!r}")


DAY = Day(11, Part(part_one), Part(part_two, naive=part_two_naive))
