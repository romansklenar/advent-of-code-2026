"""Day 4: Perilous Pier. The shortest list of colours that prints a barcode when it is repeated.

An illegible colour (`?`) may be printed as any colour. Part one: the sum over all barcodes, one per line. Part two: all
lines joined are one barcode.
"""

from collections.abc import Callable

from aoc.errors import Malformed, NoAnswer
from aoc.puzzle import Day, Part
from aoc.text import lines_of_words, require_only

type Check = Callable[[str, int], bool]
"""Can a list of this length print the barcode?"""

ILLEGIBLE = "?"
COLOURS = "roygbv"


def part_one_naive(text: str) -> int:
    return sum(_shortest_list(barcode, _prints_from_left_to_right) for barcode in _parse(text))


def part_two_naive(text: str) -> int:
    return _shortest_list(_joined(_parse(text)), _prints_from_left_to_right)


def part_one(text: str) -> int:
    return sum(_shortest_list(barcode, _prints) for barcode in _parse(text))


def part_two(text: str) -> int:
    return _shortest_list(_joined(_parse(text)), _prints)


def _prints_from_left_to_right(barcode: str, length: int) -> bool:
    """Notes the colour each instruction must have, until a legible colour contradicts it."""
    instructions: dict[int, str] = {}
    return all(
        instructions.setdefault(position % length, colour) == colour
        for position, colour in enumerate(barcode)
        if colour != ILLEGIBLE
    )


def _prints(barcode: str, length: int) -> bool:
    """Each instruction prints every `length`-th position, so these must not show two different legible colours."""
    # A set, not a comparison of neighbours: a `?` matches both of its neighbours, which need not match each other.
    return all(len(set(barcode[first::length]) - {ILLEGIBLE}) <= 1 for first in range(length))


def _shortest_list(barcode: str, prints: Check) -> int:
    # One instruction per position always works, so there is a result for every barcode that is not empty.
    return next(length for length in range(1, len(barcode) + 1) if prints(barcode, length))


def _joined(barcodes: list[str]) -> str:
    if not barcodes:
        raise NoAnswer("no barcode to print")
    return "".join(barcodes)


def _parse(text: str) -> list[str]:
    lines = lines_of_words(text)
    if any(len(line) > 1 for line in lines):
        raise Malformed("a blank inside a barcode")
    barcodes = [barcode for [barcode] in lines]
    require_only("".join(barcodes), COLOURS + ILLEGIBLE)
    return barcodes


DAY = Day(4, Part(part_one, naive=part_one_naive), Part(part_two, naive=part_two_naive))
