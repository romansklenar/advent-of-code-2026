"""Day 12, the best variant: the same blocks and the same search over flat lists."""

from heapq import heappop, heappush

from aoc.errors import NoAnswer, Unsupported
lazy from aoc.day12 import EAST, WEST, WORKSHOP, DoorGrid, parse_rooms, rooms_by_level

type Exits = list[tuple[int, int]]
"""Where the way through a block leads from one of its doors: how much higher the number of the other door is, and the
steps to the door that faces it, in the next block."""

CELLS: dict[str, list[Exits]] = {
    ".": [[(other - side, 1) for other in range(4) if other != side] for side in range(4)],
    "#": [[], [], [], []],
}


def part_one_best(text: str, expansions: int = 8) -> int:
    rooms, size = parse_rooms(text)
    grid = DoorGrid(size)
    count = len(grid.facing)
    # A door that leads out of the block faces a door outside, whose number is higher by the count of the doors.
    facing = [door + count if near is None else near for door, near in enumerate(grid.facing)]

    lowest, *others = reversed(rooms_by_level(rooms, expansions + 2))
    blocks = {name: _measure(grid, facing, rooms[name].mundane, CELLS) for name in lowest}
    for names in others:
        blocks = {name: _measure(grid, facing, rooms[name].recursive, blocks) for name in names}
    for offset, steps in blocks[WORKSHOP][WEST]:
        if offset == EAST - WEST:
            return steps - 1  # without the one that leaves the workshop
    raise NoAnswer("no way across the workshop")


def _measure(grid: DoorGrid, facing: list[int], diagram: str, blocks: dict[str, list[Exits]]) -> list[Exits]:
    """The block made of this diagram, filled with the blocks of the level below."""
    exits = [door_exits for name in diagram for door_exits in blocks[name]]
    for start in grid.side_doors:
        # Most of them are closed. A way that comes back to the same door is no way through.
        if exits[start] and any(
            door >= len(exits) and door != facing[start] for door in _fewest_steps(exits, facing, start)
        ):
            raise Unsupported("a room can be entered away from the middle of its sides")
    block: list[Exits] = [[], [], [], []]
    for side in range(3):
        steps = _fewest_steps(exits, facing, grid.main_doors[side])
        for other in range(side + 1, 4):
            outside = facing[grid.main_doors[other]]
            if outside in steps:
                block[side].append((other - side, steps[outside]))
                block[other].append((side - other, steps[outside]))
    return block


def _fewest_steps(exits: list[Exits], facing: list[int], start: int) -> dict[int, int]:
    """Dijkstra's algorithm: the steps from this door to every one that can be entered from it, and to those outside."""
    fewest: dict[int, int] = {}
    heap = [(0, start)]
    while heap:
        here, door = heappop(heap)
        if door in fewest:
            continue
        fewest[door] = here
        if door < len(exits):
            for offset, steps in exits[door]:
                near = facing[door + offset]
                if near not in fewest:
                    heappush(heap, (here + steps, near))
    return fewest
