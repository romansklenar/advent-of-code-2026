"""Day 6: Obscured Airfield. The wires of a tangled n × n grid of lights show where each light belongs."""

from collections import defaultdict, deque
from collections.abc import Callable, Iterable
from itertools import product
from math import isqrt

from aoc.errors import Malformed, NoAnswer
from aoc.puzzle import Day, Part
from aoc.text import to_number, words

type Spot = tuple[int, int]
type Wiring = dict[int, set[int]]
"""The lights at the other ends of each light's wires."""
type Layout = Callable[[Wiring, int], dict[int, Spot]]
"""Finds the spot of each light in a grid of the given side. On other wiring the spots may be nonsense, as
`_untangle` checks them."""

ANCHORS: dict[int, Spot] = {1: (47, 30), 2: (29, 59), 3: (56, 35)}
WANTED = 2026

_ORIENTATIONS: tuple[Callable[[int, int], Spot], ...] = (
    lambda x, y: (x, y),
    lambda x, y: (-y, x),
    lambda x, y: (-x, -y),
    lambda x, y: (y, -x),
    lambda x, y: (-x, y),
    lambda x, y: (-y, -x),
    lambda x, y: (x, -y),
    lambda x, y: (y, x),
)


def part_one_naive(text: str) -> int:
    return _middle(_untangle(text, _by_distances))


def part_two_naive(text: str, anchors: dict[int, Spot] = ANCHORS, wanted: int = WANTED) -> str:
    return _locate(_untangle(text, _by_distances), anchors, wanted)


def _by_distances(wiring: Wiring, side: int) -> dict[int, Spot]:
    """The distances to the two ends of the top row: their sum gives the row, their difference the column."""
    corners = [light for light, others in wiring.items() if len(others) == 2]
    if len(corners) != 4:
        raise Malformed("not a square grid")
    left, *others = corners
    from_left = _distances(wiring, left)
    # The opposite corner is twice as far away as the other two.
    right = min(others, key=lambda light: from_left.get(light, len(wiring)))
    from_right = _distances(wiring, right)
    if not wiring.keys() == from_left.keys() == from_right.keys():
        raise Malformed("not a square grid")
    last = side - 1
    return {
        light: ((from_left[light] - from_right[light] + last) // 2, (from_left[light] + from_right[light] - last) // 2)
        for light in wiring
    }


def _distances(wiring: Wiring, start: int) -> dict[int, int]:
    distances = {start: 0}
    queue = deque([start])
    while queue:
        light = queue.popleft()
        for other in wiring[light]:
            if other not in distances:
                distances[other] = distances[light] + 1
                queue.append(other)
    return distances


def part_one(text: str) -> int:
    return _middle(_untangle(text, _row_by_row))


def part_two(text: str, anchors: dict[int, Spot] = ANCHORS, wanted: int = WANTED) -> str:
    return _locate(_untangle(text, _row_by_row), anchors, wanted)


def _row_by_row(wiring: Wiring, side: int) -> dict[int, Spot]:
    """The top row follows the edge from a corner; below each light then comes its only unplaced neighbour."""
    unplaced = set(wiring)

    def place(candidates: Iterable[int]) -> int:
        # In a grid any candidate will do. min() only makes the choice independent of the order of a set.
        light = min(candidates, default=None)
        if light is None:
            raise Malformed("not a square grid")
        unplaced.remove(light)
        return light

    row = [place(light for light, others in wiring.items() if len(others) == 2)]
    while len(row) < side:
        row.append(place(light for light in wiring[row[-1]] & unplaced if len(wiring[light]) < 4))
    rows = [row]
    while len(rows) < side:
        rows.append([place(wiring[above] & unplaced) for above in rows[-1]])
    return {light: (x, y) for y, row in enumerate(rows) for x, light in enumerate(row)}


def _untangle(text: str, layout: Layout) -> dict[int, Spot]:
    """The spot of each light, once it is certain that the wires are exactly those of a square grid."""
    wiring = _parse(text)
    if not wiring:
        raise NoAnswer("no lights")
    side = isqrt(len(wiring))
    # Every wire is in the wiring twice, once from each end.
    if len(wiring) != side * side or sum(map(len, wiring.values())) != 4 * side * (side - 1):
        raise Malformed("not a square grid")
    spots = layout(wiring, side)
    # One light on every spot and as many wires as a grid has: if they all join neighbours, none is missing.
    if set(spots.values()) != set(product(range(side), repeat=2)) or not all(
        _are_neighbours(spots[light], spots[other]) for light, others in wiring.items() for other in others
    ):
        raise Malformed("not a square grid")
    return spots


def _are_neighbours(one: Spot, other: Spot) -> bool:
    return abs(one[0] - other[0]) + abs(one[1] - other[1]) == 1


def _middle(spots: dict[int, Spot]) -> int:
    side = isqrt(len(spots))
    if side % 2 == 0:
        raise NoAnswer("a grid with an even side has no middle")
    middle = (side // 2, side // 2)
    return next(light for light, spot in spots.items() if spot == middle)


def _locate(spots: dict[int, Spot], anchors: dict[int, Spot], wanted: int) -> str:
    """Where the wanted light is once the grid is turned, flipped and shifted so that the anchors fit."""
    if not spots.keys() >= {wanted, *anchors}:
        raise NoAnswer("a light is missing")
    found = set()
    for orient in _ORIENTATIONS:
        shifts = set()
        for light, (anchor_x, anchor_y) in anchors.items():
            x, y = orient(*spots[light])
            shifts.add((anchor_x - x, anchor_y - y))
        if len(shifts) == 1:
            [(shift_x, shift_y)] = shifts
            x, y = orient(*spots[wanted])
            found.add((x + shift_x, y + shift_y))
    # Anchors on one line fit two orientations, which agree only about the lights on that line.
    if len(found) != 1:
        raise NoAnswer(f"the anchors leave {len(found)} places for the light")
    [(x, y)] = found
    return f"{x},{y}"


def _parse(text: str) -> Wiring:
    wiring: Wiring = defaultdict(set)
    for word in words(text):
        match word.split("-"):
            case [first, rest]:
                light = to_number(first)
                others = [to_number(other) for other in rest.split(",")]
            case _:
                raise Malformed(f"not a light and its wires: {word[:30]!r}")
        if light in others:
            raise Malformed(f"light {light} is wired to itself")
        for other in others:
            wiring[light].add(other)
            wiring[other].add(light)
    return wiring


DAY = Day(6, Part(part_one, naive=part_one_naive), Part(part_two, naive=part_two_naive))
