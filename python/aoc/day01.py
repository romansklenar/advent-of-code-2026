"""Day 1: Dusty Shed. The product of the three most common (part one) and least common (part two) IDs.

On equal counts the smaller ID ranks first.
"""

from collections import Counter
from heapq import nsmallest
from math import prod

from aoc.errors import NoAnswer
from aoc.puzzle import Day, Part
from aoc.text import to_number, words


def part_one_naive(text: str) -> int:
    """Counts each distinct ID by going through the whole list again, then sorts them all."""
    ids = _parse(text)
    return _product_of_three(sorted(set(ids), key=lambda id_: (-ids.count(id_), id_))[:3])


def part_two_naive(text: str) -> int:
    ids = _parse(text)
    return _product_of_three(sorted(set(ids), key=lambda id_: (ids.count(id_), id_))[:3])


def part_one(text: str) -> int:
    # Not Counter.most_common(3): it ranks equal counts by their order in the list.
    counts = Counter(_parse(text))
    return _product_of_three(nsmallest(3, counts, key=lambda id_: (-counts[id_], id_)))


def part_two(text: str) -> int:
    counts = Counter(_parse(text))
    return _product_of_three(nsmallest(3, counts, key=lambda id_: (counts[id_], id_)))


def _product_of_three(ids: list[int]) -> int:
    if len(ids) < 3:
        raise NoAnswer("fewer than three distinct IDs")
    return prod(ids)


def _parse(text: str) -> list[int]:
    return [to_number(word) for word in words(text)]


DAY = Day(1, Part(part_one, naive=part_one_naive), Part(part_two, naive=part_two_naive))
