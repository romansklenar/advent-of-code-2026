"""Day 10: Icy Expanse. The fewest instructions after which every robot of a region is in a shelter, multiplied over
the regions: each instruction goes to one robot (part one) or to all robots of the region (part two).

Crystals must give every robot a compartment of its own, so robots never meet; other regions are unsupported.
"""

from collections import defaultdict
from collections.abc import Callable, Iterator
from itertools import combinations, product
from math import prod
from typing import NamedTuple

from aoc.day10_best import part_two_best
from aoc.errors import Malformed, NoAnswer, Unsupported
from aoc.puzzle import Day, Part
from aoc.text import require_only, words

type Tile = tuple[int, int]
type Tiles = tuple[Tile, ...]
"""Where the robots of a region are."""

DIRECTIONS = ((-1, 0), (1, 0), (0, -1), (0, 1))
NAIVE_LIMIT = 2**17
"""The naive versions refuse an input with more ways to place its robots."""
POSITION_LIMIT = 2**21
"""Part two stores at most so many positions of robots for the whole input, those in its tables included."""
PAIR_LIMIT = 4096
"""Two robots get a table up to this size. A larger one costs more than the search it saves."""
NEVER = 10**18
"""The distance where no broadcasts lead to a shelter: more than any real one."""


class Compartment(NamedTuple):
    """The tiles that one robot can reach."""

    distances: dict[Tile, int]
    """From the robot to every tile, in ascending order; so the robot's own tile comes first."""
    shelters: list[Tile]
    """The nearest one first."""

    def step(self, tile: Tile, direction: Tile) -> Tile:
        after = (tile[0] + direction[0], tile[1] + direction[1])
        return after if after in self.distances else tile


type Region = list[Compartment]


def part_one_naive(text: str) -> int:
    return _solve_naively(text, _after_instruction)


def part_two_naive(text: str) -> int:
    return _solve_naively(text, _after_broadcast)


def _solve_naively(text: str, successors: Callable[[Region, Tiles], Iterator[Tiles]]) -> int:
    regions = _parse(text)
    if sum(prod(len(robot.distances) for robot in region) for region in regions) > NAIVE_LIMIT:
        raise Unsupported("too many ways to place the robots for the naive search")
    return prod(_search_naively(region, successors) for region in regions)


def _search_naively(region: Region, successors: Callable[[Region, Tiles], Iterator[Tiles]]) -> int:
    """Breadth-first over the tiles of all robots together."""
    start = tuple(next(iter(robot.distances)) for robot in region)
    distances = {start: 0}
    queue = [start]
    for tiles in queue:
        if all(tile in robot.shelters for robot, tile in zip(region, tiles, strict=True)):
            return distances[tiles]
        for after in successors(region, tiles):
            if after not in distances:
                distances[after] = distances[tiles] + 1
                queue.append(after)
    raise NoAnswer("the robots can never all be in shelters")


def _after_instruction(region: Region, tiles: Tiles) -> Iterator[Tiles]:
    for index, robot in enumerate(region):
        for direction in DIRECTIONS:
            yield (*tiles[:index], robot.step(tiles[index], direction), *tiles[index + 1 :])


def _after_broadcast(region: Region, tiles: Tiles) -> Iterator[Tiles]:
    for direction in DIRECTIONS:
        yield tuple(robot.step(tile, direction) for robot, tile in zip(region, tiles, strict=True))


def part_one(text: str) -> int:
    return prod(sum(robot.distances[robot.shelters[0]] for robot in region) for region in _parse(text))


def part_two(text: str, limit: int = POSITION_LIMIT) -> int:
    return solve_regions(text, limit, _fewest_broadcasts)


def solve_regions(text: str, limit: int, search: Callable[[list[Maze], int], tuple[int, int]]) -> int:
    """`search` gives the fewest broadcasts of a region and how many positions it stored, `limit` at most."""
    answer = 1
    for region in _parse(text):
        broadcasts, stored = search([Maze(robot) for robot in region], limit)
        answer *= broadcasts
        limit -= stored
    return answer


class Maze:
    """A compartment with numbers for tiles. The robot starts on tile 0."""

    def __init__(self, robot: Compartment) -> None:
        numbers = {tile: number for number, tile in enumerate(robot.distances)}
        self.size = len(numbers)
        self.shelters = [numbers[tile] for tile in robot.shelters]
        # For every direction, the tile where a broadcast leads from each tile.
        self.steps = [[numbers[robot.step(tile, direction)] for tile in numbers] for direction in DIRECTIONS]


NOBODY = Maze(Compartment({(0, 0): 0}, [(0, 0)]))
"""Always in a shelter: a robot alone is a pair with nobody."""


class Estimate:
    """What the hardest robot, or the hardest pair of robots with a table, still needs. It is never more than what all
    the robots together need, and one broadcast changes it by at most one."""

    def __init__(self, mazes: list[Maze], limit: int) -> None:
        sizes = [maze.size for maze in mazes]
        self.stored = sum(sizes)
        pairs = []
        for i, j in combinations(range(len(mazes)), 2):
            if self.stored > limit:  # inside the loop, as thousands of robots have millions of pairs
                break
            if sizes[i] * sizes[j] <= PAIR_LIMIT:
                pairs.append((i, j))
                self.stored += sizes[i] * sizes[j]
        if self.stored > limit:
            raise Unsupported("too many positions in the tables")
        self.robots = [[row[0] for row in _pair_distances(maze, NOBODY)] for maze in mazes]
        self.pairs = [(i, j, _pair_distances(mazes[i], mazes[j])) for i, j in pairs]

    def broadcasts(self, tiles: list[int]) -> int:
        return max(
            max([distances[tile] for distances, tile in zip(self.robots, tiles, strict=True)], default=0),
            max([distances[tiles[i]][tiles[j]] for i, j, distances in self.pairs], default=0),
        )


def _fewest_broadcasts(mazes: list[Maze], limit: int) -> tuple[int, int]:
    """A* over the joint positions. As the estimate is never too high and changes by at most one per broadcast, the
    first position taken from the queue with nothing left to do is the answer."""
    estimate = Estimate(mazes, limit)
    # A joint position is one integer with a field of `width` bits for the tile of every robot.
    width = field_width(mazes)
    mask = (1 << width) - 1
    shifts = [width * robot for robot in range(len(mazes))]
    directions = [[maze.steps[direction] for maze in mazes] for direction in range(len(DIRECTIONS))]

    fewest = {0: 0}
    # Stacks of (broadcasts made, position), by the broadcasts made + estimated.
    queue = defaultdict(list, {estimate.broadcasts([0] * len(mazes)): [(0, 0)]})
    while (total := min(queue, default=NEVER)) < NEVER:
        while queue[total]:
            made, position = queue[total].pop()
            if made == total:
                return total, estimate.stored + len(fewest)
            if made > fewest[position]:
                continue
            made += 1
            tiles = [position >> shift & mask for shift in shifts]
            for steps in directions:
                after = [step[tile] for step, tile in zip(steps, tiles, strict=True)]
                following = sum([tile << shift for tile, shift in zip(after, shifts, strict=True)])
                if made < fewest.get(following, NEVER):
                    fewest[following] = made
                    queue[made + estimate.broadcasts(after)].append((made, following))
            if estimate.stored + len(fewest) > limit:
                raise Unsupported("too many joint positions")
        del queue[total]
    raise NoAnswer("no broadcasts bring all robots into shelters at once")


def field_width(mazes: list[Maze]) -> int:
    return max((maze.size for maze in mazes), default=0).bit_length()


def _pair_distances(one: Maze, other: Maze) -> list[list[int]]:
    """The fewest broadcasts that bring both robots into shelters at once, for each pair of their tiles: breadth-first,
    backwards from the shelters."""
    origins = [(_origins(ones), _origins(others)) for ones, others in zip(one.steps, other.steps, strict=True)]
    distances = [[NEVER] * other.size for _ in range(one.size)]
    queue = list(product(one.shelters, other.shelters))
    for i, j in queue:
        distances[i][j] = 0
    for i, j in queue:
        distance = distances[i][j] + 1
        for ones, others in origins:
            for before in ones[i]:
                row = distances[before]
                for other_before in others[j]:
                    if row[other_before] == NEVER:
                        row[other_before] = distance
                        queue.append((before, other_before))
    return distances


def _origins(steps: list[int]) -> list[list[int]]:
    """For every tile, the tiles from which the step leads to it."""
    origins: list[list[int]] = [[] for _ in steps]
    for tile, after in enumerate(steps):
        origins[after].append(tile)
    return origins


def _parse(text: str) -> list[Region]:
    """Checks the whole input, so that every version reports the same error."""
    regions = [_compartments(tiles) for tiles in _maps(text)]
    if not regions:
        raise NoAnswer("no region")
    if not all(robot.shelters for region in regions for robot in region):
        raise NoAnswer("a robot cannot reach a shelter")
    return regions


def _maps(text: str) -> list[dict[Tile, str]]:
    """The tiles of every region that are not crystals. So everything around the rows, which may differ in length,
    counts as crystal."""
    maps: list[dict[Tile, str]] = []
    inside = False
    for y, line in enumerate(text.split("\n")):
        match words(line):
            case []:
                inside = False
            case [row] if line.startswith(row):
                require_only(row, "#.@S")
                if not inside:
                    maps.append({})
                    inside = True
                maps[-1].update({(y, x): tile for x, tile in enumerate(row) if tile != "#"})
            case _:
                raise Malformed("a blank inside a region")
    return maps


def _compartments(tiles: dict[Tile, str]) -> Region:
    return [_compartment(tiles, start) for start, tile in tiles.items() if tile == "@"]


def _compartment(tiles: dict[Tile, str], start: Tile) -> Compartment:
    """Breadth-first from the robot."""
    distances = {start: 0}
    queue = [start]
    for y, x in queue:
        for dy, dx in DIRECTIONS:
            after = (y + dy, x + dx)
            if after in tiles and after not in distances:
                if tiles[after] == "@":
                    raise Unsupported("two robots in one compartment")
                distances[after] = distances[y, x] + 1
                queue.append(after)
    return Compartment(distances, [tile for tile in queue if tiles[tile] == "S"])


DAY = Day(10, Part(part_one, naive=part_one_naive), Part(part_two, naive=part_two_naive, best=part_two_best))
