import random
import time
from collections import Counter

from aoc import data, day10
from aoc.day10 import DAY, Tile
from aoc.day10_best import part_two_best
from aoc.errors import Malformed, NoAnswer, Unsupported
from aoc.puzzle import Outcome
from tests import support


def random_region(rng: random.Random, robots: int, rooms: int, reachable: float = 0.5) -> str:
    """Mazes of `rooms` × `rooms` rooms side by side, each with a robot and a shelter. Often the shelters are where a
    random series of broadcasts leads the robots, so that part two has an answer; else they are anywhere."""
    mazes = [random_maze(rng, rooms) for _ in range(robots)]
    starts = [rng.choice(sorted(maze)) for maze in mazes]
    broadcast = rng.random() < reachable
    ends = starts
    while any(start == end for start, end in zip(starts, ends, strict=True)):
        ends = after_broadcasts(rng, mazes, starts) if broadcast else [rng.choice(sorted(maze)) for maze in mazes]
    size = 2 * rooms + 1
    rows = [["#"] * (size * robots) for _ in range(size)]
    for index, (maze, start, end) in enumerate(zip(mazes, starts, ends, strict=True)):
        for tiles, letter in ((maze, "."), ({end}, "S"), ({start}, "@")):
            for y, x in tiles:
                rows[y][index * size + x] = letter
    return "\n".join("".join(row) for row in rows)


def after_broadcasts(rng: random.Random, mazes: list[set[Tile]], tiles: list[Tile]) -> list[Tile]:
    for dy, dx in rng.choices(day10.DIRECTIONS, k=30):
        tiles = [
            (y + dy, x + dx) if (y + dy, x + dx) in maze else (y, x) for maze, (y, x) in zip(mazes, tiles, strict=True)
        ]
    return tiles


def random_maze(rng: random.Random, rooms: int) -> set[Tile]:
    """The open tiles: rooms at odd coordinates, joined to a tree, and sometimes a wall more is open."""
    maze = {(1, 1)}
    while len(maze) < 2 * rooms * rooms - 1:
        y, x = rng.choice(sorted((y, x) for y, x in maze if y % 2 and x % 2))
        dy, dx = rng.choice(day10.DIRECTIONS)
        room = (y + 2 * dy, x + 2 * dx)
        if room not in maze and all(0 < coordinate < 2 * rooms for coordinate in room):
            maze |= {room, (y + dy, x + dx)}
    if rng.random() < 0.5:
        maze.add((2, 2 * rng.randint(1, rooms) - 1))
    return maze


class Day10Test(support.DayTest):
    day = DAY

    def test_example(self) -> None:
        self.expect(1, data.example(10), 28 * 36 * 48)
        self.expect(2, data.example(10), 21 * 16 * 34)

    def test_example_by_region(self) -> None:
        regions = data.example(10).strip("\n").split("\n\n")
        for region, one_by_one, broadcasts in zip(regions, (28, 36, 48), (21, 16, 34), strict=True):
            self.expect(1, region, one_by_one)
            self.expect(2, region, broadcasts)

    def test_one_robot_takes_the_nearest_shelter(self) -> None:
        self.expect(support.BOTH, "#S...@..S#", 3)

    def test_robots_that_move_as_one(self) -> None:
        self.expect(1, "#@..S#@..S#", 6)
        self.expect(2, "#@..S#@..S#", 3)

    def test_a_robot_waits_at_a_crystal(self) -> None:
        self.expect(1, "#@S#@..S#", 4)
        self.expect(2, "#@S#@..S#", 3)

    def test_a_robot_leaves_its_shelter_and_returns(self) -> None:
        # Right, right, down, left: the first robot crosses its shelter, and the second one waits for it at the end.
        region = "#@S.#@..#\n#######S#"
        self.expect(support.BOTH, region, 4)

    def test_robots_that_no_broadcast_shelters_together(self) -> None:
        self.expect(1, "#@.S#S.@#", 4)
        self.expect_error(2, "#@.S#S.@#", NoAnswer)

    def test_no_shelter_within_reach(self) -> None:
        for text in ("@", "@#S", "@S\n\n@.\n", "@\n#S"):
            self.expect_error(support.BOTH, text, NoAnswer)

    def test_no_region(self) -> None:
        for text in ("", "\n", " \r\n\t\n"):
            self.expect_error(support.BOTH, text, NoAnswer)

    def test_a_region_without_robots_needs_nothing(self) -> None:
        for text in ("###", "S.", "@S\n\n..\n"):
            self.expect(support.BOTH, text, 0)

    def test_crystals_surround_rows_of_any_length(self) -> None:
        # The way down leads through the only tile of the second row, not past its end or around the map.
        self.expect(support.BOTH, "@....\n.\n....S", 6)
        self.expect_error(support.BOTH, "@..\n#\n..S", NoAnswer)
        self.expect_error(support.BOTH, "@.#S", NoAnswer)

    def test_blanks_and_blank_lines(self) -> None:
        self.expect(support.BOTH, "\r\n@.S  \r\n###\t\r\n \r\n\r\n@..S\r\n", 6)

    def test_malformed_regions(self) -> None:
        for text in ("@.x.S", " @S", "@ S", "@S\n\n@s", "@.S\u00a0", "@\u0664S"):
            self.expect_error(support.BOTH, text, Malformed)

    def test_robots_in_one_compartment(self) -> None:
        for text in ("@@SS", "@.S.@", "@S\n\nS@\n.@"):
            self.expect_error(support.BOTH, text, Unsupported)

    def test_every_region_is_checked_before_any_is_solved(self) -> None:
        malformed, unsupported, no_shelter, unsolvable = "@?", "@S@", "@.", "@.S#S.@"
        self.expect_error(support.BOTH, "\n\n".join((unsolvable, no_shelter, unsupported, malformed)), Malformed)
        self.expect_error(support.BOTH, "\n\n".join((unsolvable, no_shelter, unsupported)), Unsupported)
        self.expect_error(support.BOTH, "\n\n".join(("###", unsolvable, no_shelter)), NoAnswer)

    def test_a_joint_position_beyond_64_bits(self) -> None:
        region = "#".join(["@..S"] * 30)
        self.expect(1, region, 90, naive_may_refuse=True)
        self.expect(2, region, 3, naive_may_refuse=True)

    def test_an_answer_beyond_64_bits(self) -> None:
        self.expect(support.BOTH, "\n\n".join(["@..S"] * 70), 3**70)

    def test_the_limit_of_positions_is_for_the_whole_input(self) -> None:
        region = "@..S"
        # Four positions in the table and four in the search. The best version also stores five for each entry of its
        # halves: four entries for the robot and one for the empty half.
        for part_two, stored in ((day10.part_two, 4 + 4), (part_two_best, 4 + 4 + 5 * (4 + 1))):
            self.assertEqual(part_two(region, limit=stored), 3)
            self.assertEqual(part_two(f"{region}\n\n{region}", limit=2 * stored), 9)
            for text, limit in ((region, stored - 1), (region, 3), (f"{region}\n\n{region}", 2 * stored - 1)):
                with self.assertRaises(Unsupported):
                    part_two(text, limit=limit)

    def test_thousands_of_robots_are_refused_at_once(self) -> None:
        # They have millions of pairs, and only listing those would fill the memory.
        begin = time.process_time()
        self.expect_error(2, "@S#" * 10_000, Unsupported, naive_may_refuse=True)
        self.assertLess(time.process_time() - begin, 3)

    def test_the_naive_versions_refuse_a_large_region(self) -> None:
        region = "#".join(["@......S"] * 6)
        for part_naive in (day10.part_one_naive, day10.part_two_naive):
            with self.assertRaises(Unsupported):
                part_naive(region)

    def test_random_regions(self) -> None:
        rng = random.Random(2026)
        outcomes = Counter[type[Outcome]]()
        for _ in range(250):
            regions = [random_region(rng, robots=rng.randint(1, 3), rooms=2) for _ in range(rng.randint(1, 2))]
            if rng.random() < 0.1:
                regions.append(rng.choice(("@.", "@.@S", "@.!", "...")))
            text = "\n\n".join(regions)
            self.expect_agreement(support.BOTH, text)
            outcomes[type(self.outcome(2, text))] += 1
        self.assertGreater(outcomes[str], 80)
        self.assertGreater(outcomes[NoAnswer], 40)
        self.assertGreater(min(outcomes[Malformed], outcomes[Unsupported]), 0)

    def test_random_regions_too_large_for_the_table_of_a_pair(self) -> None:
        # Without that table, only an exhausted search shows that there is no answer.
        rng = random.Random(10)
        for _ in range(15):
            text = random_region(rng, robots=2, rooms=6)
            self.expect_agreement(2, text)
            self.assertIsInstance(self.outcome(2, text), str)
            # The same maze twice, so the robots move as one, but with different shelters.
            one = random_region(rng, robots=1, rooms=6)
            other = one.replace("S", ".").replace(".", "S", 1)
            if one != other:
                region = "\n".join(map("".join, zip(one.split("\n"), other.split("\n"), strict=True)))
                self.expect_error(2, region, NoAnswer)

    def test_random_regions_of_many_robots(self) -> None:
        """Too many for the naive version."""
        rng = random.Random(8)
        outcomes = Counter[type[Outcome]]()
        for _ in range(20):
            text = random_region(rng, robots=7, rooms=3, reachable=1.0)
            reference, best = (version.outcome(text) for version in DAY.parts[1].versions if version.name != "naive")
            self.assertEqual(reference, best)
            outcomes[type(self.outcome(2, text))] += 1
        self.assertEqual(outcomes, {str: 20})
