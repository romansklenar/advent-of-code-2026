"""Day 9: Peaceful Parlor. Every trace connects to two of its four neighbours: deduce the damaged ones and add up
the print times, in part one of the traces known by then, in part two of the single circuit through all of them.
"""

from collections.abc import Iterable, Iterator
from itertools import islice

from aoc.day09_best import part_one_best, part_two_best
from aoc.errors import Malformed, NoAnswer, Unsupported
from aoc.puzzle import Day, Part
from aoc.text import require_only

# The sides of a tile; a set of them is their sum.
UP, RIGHT, DOWN, LEFT = 1, 2, 4, 8
OBSTRUCTION, DAMAGED = "#", "."
# The sides to which a trace connects, and the time to print it.
SHAPES = {"|": UP | DOWN, "-": LEFT | RIGHT, "F": DOWN | RIGHT, "7": DOWN | LEFT, "L": UP | RIGHT, "J": UP | LEFT}
PRINT_TIMES = {SHAPES["|"]: 2, SHAPES["-"]: 3, SHAPES["F"]: 5, SHAPES["7"]: 7, SHAPES["L"]: 11, SHAPES["J"]: 13}
ALL_SIDES = UP | RIGHT | DOWN | LEFT
# The sides to which a tile may connect.
CONNECTS = SHAPES | {OBSTRUCTION: 0, DAMAGED: ALL_SIDES}

type _Side = tuple[int, int, int, int]
"""A tile, one of its sides, the neighbour there, and the neighbour's side that faces back."""

NAIVE_SIZE = 6
SEARCH_STEPS = 2**21


def part_one_naive(text: str) -> int:
    """Crosses out the shapes that fit no shape of a neighbour, over the whole board until nothing changes."""
    tiles, width = parse(text)
    candidates = [_candidates(tile) for tile in tiles]
    changed = True
    while changed:
        changed = False
        for tile in range(width, len(tiles) - width):
            for side, step, opposite in _directions(width):
                connects = {bool(shape & opposite) for shape in candidates[tile + step]}
                fitting = [shape for shape in candidates[tile] if bool(shape & side) in connects]
                if not fitting:
                    raise NoAnswer("no shape fits a trace")
                if len(fitting) < len(candidates[tile]):
                    candidates[tile] = fitting
                    changed = True
    return _print_time((shapes[0] if len(shapes) == 1 else 0 for shapes in candidates), width)


def part_two_naive(text: str) -> int:
    """Draws the board tile by tile in every way that fits, and only then looks for single circuits."""
    tiles, width = parse(text)
    if width - 1 > NAIVE_SIZE or len(tiles) // width - 2 > NAIVE_SIZE:  # without the frame
        raise Unsupported(f"more than {NAIVE_SIZE} rows or columns to draw in every way")
    drawings: list[tuple[int, ...]] = [(0,) * width]
    for tile in tiles[width:]:
        drawings = [
            (*drawing, shape)
            for drawing in drawings
            for shape in _candidates(tile)
            if bool(shape & UP) == bool(drawing[-width] & DOWN) and bool(shape & LEFT) == bool(drawing[-1] & RIGHT)
        ]
    return _only([_print_time(drawing, width) for drawing in drawings if _is_circuit(drawing, width)])


def _candidates(tile: str) -> list[int]:
    return list(SHAPES.values()) if tile == DAMAGED else [SHAPES.get(tile, 0)]


def _is_circuit(drawing: tuple[int, ...], width: int) -> bool:
    """Follows the traces from the first one until it is back, and compares the length with their number."""
    traces = [tile for tile, shape in enumerate(drawing) if shape]
    tile, came_from, length = traces[0] if traces else 0, 0, 0
    while traces and (length == 0 or tile != traces[0]):
        for side, step, opposite in _directions(width):
            if drawing[tile] & side and side != came_from:
                tile, came_from = tile + step, opposite
                break
        length += 1
    return 0 < length == len(traces)


def part_one(text: str) -> int:
    board = _Board(*parse(text))
    board.deduce()
    return board.print_time()


def part_two(text: str, search_steps: int = SEARCH_STEPS) -> int:
    circuits = _Circuit(*parse(text)).repairs(search_steps)
    return _only(list(islice(circuits, 2)))  # a second circuit is enough to know that the first is not the only one


class _Board:
    """Decides sides, not shapes. A side of a trace is joined to the neighbour, ruled out, or open: still possible,
    but not joined. The two neighbours always agree about it."""

    def __init__(self, tiles: str, width: int) -> None:
        self.width = width
        self.directions = _directions(width)
        wanted = [CONNECTS[tile] for tile in tiles]
        self.traces = [tile for tile, sides in enumerate(wanted) if sides]
        self.joined = [0] * len(tiles)
        self.possible = [0] * len(tiles)
        for tile in self.traces:
            for side, step, opposite in self.directions:
                if wanted[tile] & side and wanted[tile + step] & opposite:
                    self.possible[tile] |= side
        self.unsettled = self.traces.copy()
        self.decisions: list[_Side] = []

    def deduce(self) -> None:
        """A trace with two sides joined has no others; one with only two possible sides has both joined."""
        joined, possible = self.joined, self.possible
        while self.unsettled:
            tile = self.unsettled.pop()
            if possible[tile].bit_count() < 2:
                raise NoAnswer("a trace connects to fewer than two neighbours")
            if joined[tile] == possible[tile]:
                continue
            if joined[tile].bit_count() == 2:
                decide = self.rule_out
            elif possible[tile].bit_count() == 2:
                decide = self.join
            else:
                continue
            for side, step, opposite in self.directions:
                if possible[tile] & ~joined[tile] & side:  # looked up again, as joining one side may rule out another
                    decide(tile, side, tile + step, opposite)

    def join(self, tile: int, side: int, neighbour: int, opposite: int) -> None:
        if self.joined[tile].bit_count() == 2 or self.joined[neighbour].bit_count() == 2:
            raise NoAnswer("a trace connects to more than two neighbours")
        self.joined[tile] |= side
        self.joined[neighbour] |= opposite
        self._decided(tile, side, neighbour, opposite)

    def rule_out(self, tile: int, side: int, neighbour: int, opposite: int) -> None:
        self.possible[tile] -= side
        self.possible[neighbour] -= opposite
        self._decided(tile, side, neighbour, opposite)

    def _decided(self, tile: int, side: int, neighbour: int, opposite: int) -> None:
        self.decisions.append((tile, side, neighbour, opposite))
        self.unsettled += (tile, neighbour)

    def print_time(self) -> int:
        return _print_time(self.joined, self.width)


class _Circuit(_Board):
    """A board whose traces form a single circuit. The two ends of a path of joined traces know each other."""

    def __init__(self, tiles: str, width: int) -> None:
        super().__init__(tiles, width)
        self.other_end = list(range(len(tiles)))
        self.joins = 0

    def join(self, tile: int, side: int, neighbour: int, opposite: int) -> None:
        super().join(tile, side, neighbour, opposite)
        self.joins += 1
        # Traces inside the path keep their old values, which _take_back needs.
        first, last = self.other_end[tile], self.other_end[neighbour]
        self.other_end[first], self.other_end[last] = last, first
        if self.joins < len(self.traces) - 1:
            # The path lacks some traces, so its ends must not be joined to each other.
            for end_side, step, end_opposite in self.directions:
                if first + step == last and self.possible[first] & ~self.joined[first] & end_side:
                    self.rule_out(first, end_side, last, end_opposite)

    def repairs(self, search_steps: int) -> Iterator[int]:
        """The print time of every circuit. Where nothing follows, it joins an open side and sees what follows from
        that; then it takes this back and rules the side out.

        The limit counts the decisions taken back and the traces passed again, not the guesses: a single guess may
        decide a whole board. Whatever is not taken back happens only once."""
        self.deduce()
        undecided = [tile for tile in self.traces if not self._is_decided(tile)]
        if not self.traces or (undecided and not self._is_balanced()):
            return
        place = 0  # every trace before it in `undecided` is decided
        guesses: list[tuple[int, int]] = []  # the number of decisions before each guess, and its place
        while True:
            try:
                self.deduce()
                while place < len(undecided) and self._is_decided(undecided[place]):
                    place += 1
                if place < len(undecided):
                    guesses.append((len(self.decisions), place))
                    self.join(*self._open_side(undecided[place]))
                    continue
                yield self.print_time()
            except NoAnswer:
                pass  # the last guess was wrong
            if not guesses:
                return
            decisions, guess_place = guesses.pop()
            search_steps -= len(self.decisions) - decisions + place - guess_place
            if search_steps < 0:
                raise Unsupported("the search for the circuit takes too many steps")
            place = guess_place
            self.rule_out(*self._take_back(decisions))

    def _is_decided(self, tile: int) -> bool:
        return self.joined[tile] == self.possible[tile]

    def _is_balanced(self) -> bool:
        """Each step of a circuit changes the colour of the chessboard, so half of the traces have either colour."""
        dark = sum((tile // self.width + tile % self.width) % 2 for tile in self.traces)
        return 2 * dark == len(self.traces)

    def _open_side(self, tile: int) -> _Side:
        return next(
            (tile, side, tile + step, opposite)
            for side, step, opposite in self.directions
            if self.possible[tile] & ~self.joined[tile] & side
        )

    def _take_back(self, decisions: int) -> _Side:
        """Undoes the latest decisions until only this many are left, and returns the last one undone."""
        self.unsettled.clear()
        while True:
            tile, side, neighbour, opposite = decision = self.decisions.pop()
            if self.joined[tile] & side:
                self.joined[tile] -= side
                self.joined[neighbour] -= opposite
                self.joins -= 1
                for end in (tile, neighbour):
                    # Still joined on its other side, it is the end of a path again, whose other end it remembers.
                    other = self.other_end[end] if self.joined[end] else end
                    self.other_end[end], self.other_end[other] = other, end
            else:
                self.possible[tile] += side
                self.possible[neighbour] += opposite
            if len(self.decisions) == decisions:
                return decision


def _only(print_times: list[int]) -> int:
    if len(print_times) != 1:
        raise NoAnswer("more than one circuit" if print_times else "no single circuit")
    return print_times[0]


def _print_time(shapes: Iterable[int], width: int) -> int:
    """The sum over the framed board; an unknown shape takes no time."""
    # The frame above the board adds the 1 to the row.
    return sum(
        PRINT_TIMES[shape] * (tile // width + 1000 * (tile % width))
        for tile, shape in enumerate(shapes)
        if shape in PRINT_TIMES
    )


def _directions(width: int) -> tuple[tuple[int, int, int], ...]:
    """Each side with the step to the neighbour there, and the neighbour's side that faces back."""
    return (UP, -width, DOWN), (RIGHT, 1, LEFT), (DOWN, width, UP), (LEFT, -1, RIGHT)


def parse(text: str) -> tuple[str, int]:
    """The rows one after another and their width. Obstructions frame the board, so that every trace has four
    neighbours: a row above and below, and a column on the right, which is also to the left of the next row."""
    rows = text.replace("\r\n", "\n").strip("\n").split("\n")
    for row in rows:
        require_only(row, "".join(CONNECTS))
        if len(row) != len(rows[0]):
            raise Malformed("rows of different lengths")
    width = len(rows[0]) + 1
    frame = OBSTRUCTION * width
    return frame + "".join(row + OBSTRUCTION for row in rows) + frame, width


DAY = Day(
    9,
    Part(part_one, naive=part_one_naive, best=part_one_best),
    Part(part_two, naive=part_two_naive, best=part_two_best),
)
