"""Day 3: Foggy Forest. Squares with a tree in each of their four corners.

Part one counts those parallel to the map, part two those at any rotation.
"""

from aoc.errors import Malformed, NoAnswer
from aoc.puzzle import Day, Part
from aoc.text import require_only, words


def part_one_naive(text: str) -> int:
    return _count_by_box(_parse(text), tilted=False)


def part_two_naive(text: str) -> int:
    return _count_by_box(_parse(text), tilted=True)


def _count_by_box(rows: list[str], *, tilted: bool) -> int:
    """Tries every upright box on the map. A square touches each side of its box with one corner, all of them at the
    same offset along the side; without a tilt the offset is 0."""
    height, width = len(rows), len(rows[0])
    return sum(
        "#"
        == rows[top][left + offset]
        == rows[top + offset][left + size]
        == rows[top + size][left + size - offset]
        == rows[top + size - offset][left]
        for top in range(height)
        for left in range(width)
        for size in range(1, min(height - top, width - left))
        for offset in range(size if tilted else 1)
    )


def part_one(text: str) -> int:
    return _count_by_side(_parse(text), tilted=False)


def part_two(text: str) -> int:
    return _count_by_side(_parse(text), tilted=True)


def _count_by_side(rows: list[str], *, tilted: bool) -> int:
    """Pairs each tree with those at the other end of a possible side and looks up the other two corners.

    Walking round a square, each side is the previous one turned by 90 degrees, so exactly one of the four goes right
    and not up. Only that one is tried, so each square counts once.
    """
    height = len(rows)
    trees = [[column for column, cell in enumerate(row) if cell == "#"] for row in rows]
    squares = 0
    for top, columns in enumerate(trees):
        for left in columns:
            # The other two corners are `down` further left and `right` further down: both must stay on the map.
            for down in range(min(left + 1, height - top) if tilted else 1):
                for column in trees[top + down]:
                    right = column - left
                    if right <= 0:
                        continue
                    if top + down + right >= height:
                        break
                    if rows[top + right][left - down] == "#" == rows[top + right + down][column - down]:
                        squares += 1
    return squares


def _parse(text: str) -> list[str]:
    rows = words(text)
    if not rows:
        raise NoAnswer("no map")
    require_only("".join(rows), "#.")
    if len(set(map(len, rows))) > 1:
        raise Malformed("rows of different lengths")
    return rows


DAY = Day(3, Part(part_one, naive=part_one_naive), Part(part_two, naive=part_two_naive))
