"""Day 12: Unfathomable Workshop. The fewest steps across a map that is far too large to draw.

A block of level 0 is one cell of a mundane diagram, a block of level 1 is a mundane diagram, and every level above is a
recursive diagram filled with blocks of the level below. All that counts of a block is the fewest steps between the
doors in the middle of its four sides.
"""

from collections import deque
from collections.abc import Iterator
from heapq import heappop, heappush
from typing import NamedTuple

from aoc.day12_best import part_one_best
from aoc.errors import Malformed, NoAnswer, Unsupported
from aoc.puzzle import Day, Part
from aoc.text import lines_of_words, require_only

WORKSHOP = "T"
NORTH, EAST, SOUTH, WEST = range(4)
MAX_CELLS = 1_000_000
"""The largest map the naive version draws."""


class Room(NamedTuple):
    """Both diagrams, row after row without line ends."""

    recursive: str
    mundane: str


type Block = list[list[int | None]]
"""The fewest steps from one door to another. None: no way."""

CELLS: dict[str, Block] = {".": [[0] * 4 for _ in range(4)], "#": [[None] * 4 for _ in range(4)]}


def part_one_naive(text: str, expansions: int = 8) -> int:
    """Draws the map and searches it breadth-first from the whole left column."""
    rooms, size = parse_rooms(text)
    width = size ** (expansions + 2)
    if width**2 > MAX_CELLS:
        raise Unsupported("the map is too large to draw")
    names = [WORKSHOP]
    for _ in range(expansions + 1):
        names = _draw(names, {name: room.recursive for name, room in rooms.items()}, size)
    cells = _draw(names, {name: room.mundane for name, room in rooms.items()}, size)

    steps = {(row, 0): 0 for row in range(width) if cells[row][0] == "."}
    queue = deque(steps)
    while queue:
        row, column = position = queue.popleft()
        if column == width - 1:
            return steps[position]
        for near in ((row - 1, column), (row, column + 1), (row + 1, column), (row, column - 1)):
            if near not in steps and 0 <= near[0] < width and 0 <= near[1] < width and cells[near[0]][near[1]] == ".":
                steps[near] = steps[position] + 1
                queue.append(near)
    raise NoAnswer("no way across the workshop")


def _draw(names: list[str], diagrams: dict[str, str], size: int) -> list[str]:
    """The map with every name replaced by its diagram."""
    return [
        "".join(diagrams[name][start : start + size] for name in row)
        for row in names
        for start in range(0, size * size, size)
    ]


def part_one(text: str, expansions: int = 8) -> int:
    rooms, size = parse_rooms(text)
    grid = DoorGrid(size)
    # The first level consists of mundane diagrams, all the others of recursive ones.
    lowest, *others = reversed(rooms_by_level(rooms, expansions + 2))
    blocks = {name: _measure(grid, [CELLS[cell] for cell in rooms[name].mundane]) for name in lowest}
    for names in others:
        blocks = {name: _measure(grid, [blocks[inner] for inner in rooms[name].recursive]) for name in names}
    steps = blocks[WORKSHOP][WEST][EAST]
    if steps is None:
        raise NoAnswer("no way across the workshop")
    return steps


def rooms_by_level(rooms: dict[str, Room], levels: int) -> list[list[str]]:
    """The names of the rooms on each level of the workshop, from the top down."""
    names = [[WORKSHOP]]
    while len(names) < levels:
        names.append(list(dict.fromkeys("".join(rooms[name].recursive for name in names[-1]))))
    return names


class DoorGrid:
    """The doors of the size × size inner blocks of any block. Door 4b + s is on side s of inner block b."""

    def __init__(self, size: int) -> None:
        middle, last = size // 2, size - 1
        self.facing: list[int | None] = []
        """The door on the other side of each door. None: it leads out of the block."""
        for row in range(size):
            for column in range(size):
                door = 4 * (row * size + column)
                self.facing += [
                    door - 4 * size + SOUTH if row > 0 else None,
                    door + 4 + WEST if column < last else None,
                    door + 4 * size + NORTH if row < last else None,
                    door - 4 + EAST if column > 0 else None,
                ]
        self.main_doors = [
            4 * middle + NORTH,
            4 * (middle * size + last) + EAST,
            4 * (last * size + middle) + SOUTH,
            4 * (middle * size) + WEST,
        ]
        """The doors in the middle of the block's own sides."""
        self.side_doors = [
            door for door, facing in enumerate(self.facing) if facing is None and door not in self.main_doors
        ]


def _measure(grid: DoorGrid, inner: list[Block]) -> Block:
    """The block made of these inner blocks."""
    # The four doors describe a block only when no way through it uses another door.
    if any(grid.facing[door] is None for start in grid.side_doors for door in _reachable(grid, inner, start)):
        raise Unsupported("a room can be entered away from the middle of its sides")
    block: Block = [[None] * 4 for _ in range(4)]
    for side in range(3):  # the way back is as long, so the fourth search would find nothing new
        steps = _fewest_steps(grid, inner, grid.main_doors[side])
        for other in range(side + 1, 4):
            block[side][other] = block[other][side] = steps.get(grid.main_doors[other])
    return block


def _ways(grid: DoorGrid, inner: list[Block], door: int) -> Iterator[tuple[int, int]]:
    """The doors next to this one, with the steps to each: through the inner block, or out to the block it faces."""
    number, side = divmod(door, 4)
    for other, steps in enumerate(inner[number][side]):
        if steps is not None and other != side:
            yield door - side + other, steps
    facing = grid.facing[door]
    if facing is not None:
        yield facing, 1


def _reachable(grid: DoorGrid, inner: list[Block], start: int) -> Iterator[int]:
    """Every other door that can be reached from this one."""
    seen = {start}
    stack = [start]
    while stack:
        for door, _ in _ways(grid, inner, stack.pop()):
            if door not in seen:
                seen.add(door)
                stack.append(door)
                yield door


def _fewest_steps(grid: DoorGrid, inner: list[Block], start: int) -> dict[int, int]:
    """Dijkstra's algorithm: the steps from this door to every one that can be reached."""
    fewest: dict[int, int] = {}
    heap = [(0, start)]
    while heap:
        steps, door = heappop(heap)
        if door in fewest:
            continue
        fewest[door] = steps
        for near, more in _ways(grid, inner, door):
            if near not in fewest:
                heappush(heap, (steps + more, near))
    return fewest


def parse_rooms(text: str) -> tuple[dict[str, Room], int]:
    """The rooms by name, and the size of all their diagrams."""
    rows_of: dict[str, list[str]] = {}
    rows: list[str] = []
    for line in lines_of_words(text):
        match line:
            case ["Room", title] if len(title) == 4 and title[0] == '"' and title[2:] == '":':
                if title[1] in rows_of:
                    raise Malformed(f"room {title[1]!r} is there twice")
                rows_of[title[1]] = rows = []
            case [row] if rows_of:
                rows.append(row)
            case _:
                raise Malformed(f"neither a room's title nor a row: {' '.join(line)[:30]!r}")
    if not rows_of:
        raise NoAnswer("no rooms")
    if WORKSHOP not in rows_of:
        raise Malformed(f"no room {WORKSHOP}")

    size = len(rows_of[WORKSHOP]) // 2
    rooms = {}
    for name, rows in rows_of.items():
        if size % 2 == 0 or len(rows) != 2 * size or any(len(row) != size for row in rows):
            raise Malformed(f"room {name!r} is not two squares of the same odd size as the others")
        room = rooms[name] = Room("".join(rows[:size]), "".join(rows[size:]))
        require_only(room.recursive, "".join(rows_of))
        require_only(room.mundane, "#.")
    return rooms, size


DAY = Day(12, Part(part_one, naive=part_one_naive, best=part_one_best))
