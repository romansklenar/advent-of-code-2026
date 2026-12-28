"""Day 9, the best variant: the whole board at once. A map is an integer with one bit for each tile, so that a few
operations on integers apply a rule of the reference to every trace.
"""

from collections.abc import Iterator
from typing import NamedTuple

from aoc.errors import NoAnswer
lazy from aoc.day09 import (
    ALL_SIDES,
    CONNECTS,
    DOWN,
    LEFT,
    PRINT_TIMES,
    RIGHT,
    UP,
    parse,
    part_one,
    part_two,
)

MAX_ROUNDS = 200


class Sides(NamedTuple):
    """Two maps: of the tiles with this property on the side below, and on the side to the right. The other two
    sides of a tile belong to its neighbours."""

    down: int
    right: int

    def around(self, width: int) -> tuple[int, int, int, int]:
        """Maps of the tiles with the property above, on the right, below and on the left."""
        return self.down << width, self.right, self.down, self.right << 1


def part_one_best(text: str) -> int:
    tiles, width = parse(text)
    traces = _map(tiles, ALL_SIDES)
    deduced = _deduce(traces, width, Sides(0, 0), _possible(tiles, width), iter(range(MAX_ROUNDS)))
    if deduced is None:
        return part_one(text)
    return _print_time(deduced[0], len(tiles) // width, width)


def part_two_best(text: str) -> int:
    """Turns between the rules of part one and the loop rule. Where they leave a side open, the reference has to
    search."""
    tiles, width = parse(text)
    traces = _map(tiles, ALL_SIDES)
    joined, possible = Sides(0, 0), _possible(tiles, width)
    missing = traces.bit_count()  # joins until the circuit is complete
    other_end: dict[int, int] = {}  # of each path of joined traces
    rounds = iter(range(MAX_ROUNDS))  # one iterator, so that all calls of _deduce share the limit
    while deduced := _deduce(traces, width, joined, possible, rounds):
        before = joined
        joined, possible = deduced
        for step, new in ((width, joined.down ^ before.down), (1, joined.right ^ before.right)):
            for tile in _tiles(new):
                missing -= 1
                first, last = other_end.pop(tile, tile), other_end.pop(tile + step, tile + step)
                if first == tile + step:
                    if missing:
                        raise NoAnswer("a circuit without some of the traces")
                else:
                    other_end[first], other_end[last] = last, first
        if joined == possible:
            if not traces:
                raise NoAnswer("no traces")
            return _print_time(joined, len(tiles) // width, width)
        # A path that is still open here lacks some traces, so its ends must not be joined to each other.
        closing = Sides(
            sum(1 << first for first, last in other_end.items() if last == first + width),
            sum(1 << first for first, last in other_end.items() if last == first + 1),
        )
        still_possible = Sides(
            possible.down & (joined.down | ~closing.down), possible.right & (joined.right | ~closing.right)
        )
        if still_possible == possible:
            break
        possible = still_possible
    return part_two(text)


def _deduce(
    traces: int, width: int, joined: Sides, possible: Sides, rounds: Iterator[int]
) -> tuple[Sides, Sides] | None:
    """A trace with only two possible sides has both joined; one with two sides joined has no others.

    None when the rounds run out: each costs a whole board, however little it decides, so a long chain of deductions
    is left to the reference."""
    for _ in rounds:
        at_least_two = _two_of(*possible.around(width))
        if at_least_two != traces:
            raise NoAnswer("a trace connects to fewer than two neighbours")
        only_two = at_least_two & ~_three_of(*possible.around(width))
        now_joined = Sides(
            joined.down | possible.down & (only_two | only_two >> width),
            joined.right | possible.right & (only_two | only_two >> 1),
        )
        if _three_of(*now_joined.around(width)):
            raise NoAnswer("a trace connects to more than two neighbours")
        full = _two_of(*now_joined.around(width))
        now_possible = Sides(
            now_joined.down | possible.down & ~(full | full >> width),
            now_joined.right | possible.right & ~(full | full >> 1),
        )
        if (now_joined, now_possible) == (joined, possible):
            return joined, possible
        joined, possible = now_joined, now_possible
    return None


def _two_of(a: int, b: int, c: int, d: int) -> int:
    """The tiles on at least two of the maps."""
    return a & b | c & d | (a | b) & (c | d)


def _three_of(a: int, b: int, c: int, d: int) -> int:
    return a & b & (c | d) | (a | b) & c & d


def _possible(tiles: str, width: int) -> Sides:
    """A side is possible when both neighbours may connect there."""
    return Sides(
        _map(tiles, DOWN) & _map(tiles, UP) >> width,
        _map(tiles, RIGHT) & _map(tiles, LEFT) >> 1,
    )


def _map(tiles: str, sides: int) -> int:
    """The tiles that may connect to one of these sides."""
    digits = {ord(tile): "1" if connects & sides else "0" for tile, connects in CONNECTS.items()}
    return int(tiles[::-1].translate(digits), 2)  # the first tile is the lowest bit, the last digit


def _tiles(tile_map: int) -> Iterator[int]:
    digits = f"{tile_map:b}"[::-1]
    tile = digits.find("1")
    while tile >= 0:
        yield tile
        tile = digits.find("1", tile + 1)


def _print_time(joined: Sides, height: int, width: int) -> int:
    """Adds up the position factors bit by bit: for each binary digit of the row and of the column, it counts the
    traces that have the digit."""
    up, right, down, left = joined.around(width)
    digits = [
        (1000 << digit, "".join("01"[column >> digit & 1] for column in range(width)) * height)
        for digit in range(width.bit_length())
    ] + [
        (1 << digit, "".join("01"[row >> digit & 1] * width for row in range(height)))
        for digit in range(height.bit_length())
    ]
    factors = [(factor, int(tiles[::-1], 2)) for factor, tiles in digits]
    on_side = {UP: up, RIGHT: right, DOWN: down, LEFT: left}
    total = 0
    for shape, print_time in PRINT_TIMES.items():
        one, other = (tile_map for side, tile_map in on_side.items() if shape & side)
        total += print_time * sum(factor * (one & other & tile_map).bit_count() for factor, tile_map in factors)
    return total
