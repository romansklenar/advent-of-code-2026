import random

from aoc import data
from aoc.day03 import DAY
from aoc.errors import Malformed, NoAnswer
from tests import support


def full_map(height: int, width: int) -> str:
    return "\n".join(["#" * width] * height)


class Day03Test(support.DayTest):
    day = DAY

    def test_example(self) -> None:
        self.expect(1, data.example(3), 5)
        self.expect(2, data.example(3), 6)

    def test_tilted_squares(self) -> None:
        # Sides of 1 and 2 cells in both mirror images, and one that stands on its corner.
        for text in (".#..\n...#\n#...\n..#.", "..#.\n#...\n...#\n.#..", ".#.\n#.#\n.#."):
            self.expect(1, text, 0)
            self.expect(2, text, 1)

    def test_other_shapes(self) -> None:
        rectangle = "#..#\n....\n#..#"
        parallelogram = "##..\n.##."
        rhombus = "..#..\n#...#\n..#.."
        three_corners = "#.#\n...\n#.."
        for text in (rectangle, parallelogram, rhombus, three_corners):
            self.expect(support.BOTH, text, 0)

    def test_squares_do_not_close_round_the_edges(self) -> None:
        # One or two corners would lie left of the map, in columns -1 and -2. Python reads those from the end of the
        # row, where there are trees.
        self.expect(support.BOTH, "#....\n.#..#\n#....", 0)
        self.expect(support.BOTH, "#....\n...#.\n.#...\n....#", 0)
        # Two corners would lie below the map.
        self.expect(support.BOTH, "#..#\n....", 0)

    def test_full_maps(self) -> None:
        for height, width in ((1, 1), (1, 9), (9, 1), (2, 2), (5, 5), (7, 7), (4, 9), (9, 4)):
            # A box of each size fits in so many places, and holds as many tilted squares as its side is long.
            places = [(height - size) * (width - size) for size in range(1, min(height, width))]
            self.expect(1, full_map(height, width), sum(places))
            self.expect(2, full_map(height, width), sum(size * count for size, count in enumerate(places, 1)))

    def test_no_trees(self) -> None:
        for text in (".", "...\n..."):
            self.expect(support.BOTH, text, 0)

    def test_no_map(self) -> None:
        for text in ("", " \r\n\n"):
            self.expect_error(support.BOTH, text, NoAnswer)

    def test_blanks_around_rows(self) -> None:
        self.expect(support.BOTH, "\r\n ##\r\n\n\t## \r\n", 1)

    def test_malformed_maps(self) -> None:
        for text in ("##\n#", "#\n##", "##\n##\n.", "##\n#x", "##\n#\u00a0", "##\n#＃", "##\u00a0##"):
            self.expect_error(support.BOTH, text, Malformed)

    def test_random_maps(self) -> None:
        rng = random.Random(2026)
        tilted_only = 0
        outcomes = set()
        for _ in range(500):
            height, width, density = rng.randint(0, 12), rng.randint(1, 12), rng.random()
            text = "\n".join(
                "".join("#" if rng.random() < density else "." for _ in range(width)) for _ in range(height)
            )
            if rng.random() < 0.1:
                text = text[1:]  # a shorter first row, or none
            self.expect_agreement(support.BOTH, text)
            parallel, any_rotation = (self.outcome(part, text) for part in support.BOTH)
            outcomes.add(type(any_rotation))
            tilted_only += isinstance(parallel, str) and parallel != any_rotation
        self.assertEqual(outcomes, {str, NoAnswer, Malformed})
        self.assertGreater(tilted_only, 100)
