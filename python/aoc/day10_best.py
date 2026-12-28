"""Day 10, part two, faster: the search of `day10.py` over two halves of the robots instead of single robots.

The robots of a half visit few joint positions compared with those of all robots. What a half does next and what it
still needs is therefore worked out once per position of the half and then only looked up.
"""

from collections import defaultdict

from aoc.errors import NoAnswer, Unsupported
lazy from aoc.day10 import DIRECTIONS, NEVER, POSITION_LIMIT, Estimate, Maze, field_width, solve_regions

POSITIONS_PER_ENTRY = 5
"""What an entry of a half stores: its own position and the four after it."""


def part_two_best(text: str, limit: int | None = None) -> int:
    # POSITION_LIMIT as the default value would be needed too early, while the two modules still import each other.
    return solve_regions(text, POSITION_LIMIT if limit is None else limit, _fewest_broadcasts)


class Half(dict[int, tuple[list[int], int]]):
    """For a position of these robots, computed when it is first needed: the four positions one broadcast later, and
    the estimate. A position has the bits of a joint position where all the other robots are on tile 0."""

    def __init__(self, mazes: list[Maze], first_bit: int, width: int, limit: int) -> None:
        super().__init__()
        self.estimate = Estimate(mazes, limit)
        self.shifts = [first_bit + width * robot for robot in range(len(mazes))]
        self.mask = (1 << width) - 1
        self.directions = [[maze.steps[direction] for maze in mazes] for direction in range(len(DIRECTIONS))]

    def __missing__(self, position: int) -> tuple[list[int], int]:
        tiles = [position >> shift & self.mask for shift in self.shifts]
        after = [
            sum([step[tile] << shift for step, tile, shift in zip(steps, tiles, self.shifts, strict=True)])
            for steps in self.directions
        ]
        self[position] = after, self.estimate.broadcasts(tiles)
        return self[position]


def _fewest_broadcasts(mazes: list[Maze], limit: int) -> tuple[int, int]:
    width = field_width(mazes)
    middle = (len(mazes) + 1) // 2
    split = width * middle
    low = Half(mazes[:middle], 0, width, limit)
    high = Half(mazes[middle:], split, width, limit - low.estimate.stored)
    tables = low.estimate.stored + high.estimate.stored
    in_low = (1 << split) - 1

    fewest = {0: 0}
    stored = tables + len(fewest)
    queue = defaultdict(list, {max(low[0][1], high[0][1]): [(0, 0)]})
    while (total := min(queue, default=NEVER)) < NEVER:
        stack = queue[total]
        while stack:
            made, position = stack.pop()
            if made == total:
                return total, stored
            if made > fewest[position]:
                continue
            made += 1
            low_position = position & in_low
            for ones, others in zip(low[low_position][0], high[position ^ low_position][0], strict=True):
                following = ones | others
                if made < fewest.get(following, NEVER):
                    fewest[following] = made
                    queue[made + max(low[ones][1], high[others][1])].append((made, following))
            stored = tables + len(fewest) + POSITIONS_PER_ENTRY * (len(low) + len(high))
            if stored > limit:
                raise Unsupported("too many joint positions")
        del queue[total]
    raise NoAnswer("no broadcasts bring all robots into shelters at once")
