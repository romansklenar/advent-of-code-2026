import random
from functools import partial
from itertools import combinations, pairwise

from aoc import data
from aoc.day06 import DAY, Spot, part_two, part_two_naive
from aoc.errors import AocError, Malformed, NoAnswer
from aoc.puzzle import Version, same
from tests import support

type Wire = tuple[int, int]

EXAMPLE_ROWS = [[4, 9, 2], [1, 6, 5], [3, 8, 7]]
EXAMPLE_ANCHORS = {1: (11, 20), 2: (10, 22), 3: (12, 20)}


def rows_of(side: int) -> list[list[int]]:
    """The lights 1, 2, 3, … row by row."""
    return [list(range(y * side + 1, (y + 1) * side + 1)) for y in range(side)]


def wires_of(rows: list[list[int]]) -> list[Wire]:
    across = [wire for row in rows for wire in pairwise(row)]
    down = [wire for upper, lower in pairwise(rows) for wire in zip(upper, lower, strict=True)]
    return across + down


def manual(wires: list[Wire]) -> str:
    return "\n".join(f"{one}-{other}" for one, other in wires)


def shuffled_manual(wires: list[Wire], rng: random.Random) -> str:
    """Each wire from a random end, the wires of a light on one line, the lines in random order."""
    lists: dict[int, list[int]] = {}
    for wire in rng.sample(wires, len(wires)):
        one, other = rng.sample(wire, 2)
        lists.setdefault(one, []).append(other)
    lines = [f"{light}-{','.join(map(str, others))}" for light, others in lists.items()]
    rng.shuffle(lines)
    return "\n".join(lines)


class Day06Test(support.DayTest):
    day = DAY

    def expect_place(self, text: str, anchors: dict[int, Spot], wanted: int, place: str | type[AocError]) -> None:
        """Part two of both versions with other anchors than the puzzle's."""
        for solve in (part_two_naive, part_two):
            if isinstance(place, str):
                self.assertEqual(solve(text, anchors, wanted), place, solve.__name__)
            else:
                with self.assertRaises(place, msg=solve.__name__):
                    solve(text, anchors, wanted)

    def test_example(self) -> None:
        self.expect(1, data.example(6), 6)
        self.expect_place(data.example(6), EXAMPLE_ANCHORS, 7, "12,22")

    def test_every_light_of_the_example(self) -> None:
        # The anchors flip the drawing over its diagonal: its rows become columns.
        for y, row in enumerate(EXAMPLE_ROWS):
            for x, light in enumerate(row):
                self.expect_place(data.example(6), EXAMPLE_ANCHORS, light, f"{10 + y},{20 + x}")

    def test_the_puzzles_own_anchors(self) -> None:
        # The example has no light 2026. This grid is made up and covers the three anchors.
        side, left, top = 45, 20, 22
        ids = iter(range(10_000, 20_000))
        given = {(47, 30): 1, (29, 59): 2, (56, 35): 3, (40, 41): 2026}
        rows = [[given.get((left + x, top + y)) or next(ids) for x in range(side)] for y in range(side)]
        self.expect(2, shuffled_manual(wires_of(rows), random.Random(6)), "40,41")
        self.expect_error(2, data.example(6), NoAnswer)

    def test_even_sides(self) -> None:
        for side in (2, 4):
            text = manual(wires_of(rows_of(side)))
            self.expect_error(1, text, NoAnswer)
            self.expect_place(text, {1: (0, 0), 2: (1, 0), 1 + side: (0, 1)}, side * side, f"{side - 1},{side - 1}")

    def test_empty_input(self) -> None:
        self.expect_error(support.BOTH, "", NoAnswer)
        self.expect_error(support.BOTH, " \r\n\n", NoAnswer)

    def test_missing_lights(self) -> None:
        text = manual(wires_of(rows_of(3)))
        self.expect_place(text, {1: (0, 0), 2: (1, 0), 4: (0, 1)}, 10, NoAnswer)
        self.expect_place(text, {1: (0, 0), 2: (1, 0), 10: (0, 1)}, 5, NoAnswer)

    def test_anchors_on_one_line(self) -> None:
        # The grid can still be flipped over the line of 1, 2 and 3, which moves every light except those on it.
        text = manual(wires_of(rows_of(4)))
        anchors = {1: (5, 5), 2: (5, 6), 3: (5, 7)}
        self.expect_place(text, anchors, 4, "5,8")
        self.expect_place(text, anchors, 5, NoAnswer)

    def test_anchors_that_fit_no_placement(self) -> None:
        text = manual(wires_of(rows_of(3)))
        for name, anchors in {
            "scaled": {1: (0, 0), 3: (4, 0), 7: (0, 4)},
            "tilted": {1: (0, 0), 2: (1, 1), 4: (-1, 1)},
            "on one point": {1: (0, 0), 2: (0, 0), 4: (0, 0)},
            "one too far": {1: (0, 0), 2: (1, 0), 4: (0, 2)},
        }.items():
            with self.subTest(name):
                self.expect_place(text, anchors, 5, NoAnswer)

    def test_repeated_wires_count_once(self) -> None:
        wires = wires_of(EXAMPLE_ROWS)
        text = manual(wires + [(other, one) for one, other in wires] + wires)
        self.expect(1, text, 6)
        self.expect(1, data.example(6) + "\n7-8,8,8", 6)

    def test_blanks_signs_and_zeros(self) -> None:
        self.expect(1, "\r\n" + data.example(6).replace("\n", " \r\n\n"), 6)
        # +7, 07 and 7 are the same light.
        self.expect(1, data.example(6).replace("7", "+7", 1).replace("8", "08", 1), 6)

    def test_ids_beyond_64_bits(self) -> None:
        self.expect(1, data.example(6).replace("6", "9" * 5000), "9" * 5000)

    def test_malformed_lines(self) -> None:
        for line in (
            "7",
            "7-",
            "-7",
            "7-8,",
            "7-,8",
            "7--8",
            "7-8-9",
            "7-x",
            "x-7",
            "7-8.0",
            "7-1_0",
            "٧-8",
            "7- 8",
            "7-8\u00a07-8",
        ):
            with self.subTest(line):
                self.expect_error(support.BOTH, line, Malformed)
                self.expect_error(support.BOTH, f"{data.example(6)}\n{line}", Malformed)

    def test_a_light_wired_to_itself(self) -> None:
        self.expect_error(support.BOTH, "7-7", Malformed)
        self.expect_error(support.BOTH, data.example(6) + "\n7-+7", Malformed)

    def test_wiring_of_other_shapes(self) -> None:
        ring = [(light, light % 9 + 1) for light in range(1, 10)]
        torus = [*wires_of(rows_of(3)), (1, 3), (4, 6), (7, 9), (1, 7), (2, 8), (3, 9)]
        star = [(1, light) for light in range(2, 17)]
        two_grids = [(one + shift, other + shift) for shift in (0, 100) for one, other in wires_of(rows_of(3))]
        # Four lights all wired to each other, and a grid of 3 x 4 with one wire more: 16 lights, 24 wires, 4 corners.
        rectangle = [list(range(first, first + 4)) for first in (1, 5, 9)]
        two_pieces = [*combinations(range(101, 105), 2), *wires_of(rectangle), (6, 11)]
        for name, wires in {
            "a single wire": [(1, 2)],
            "a ring": ring,
            "a torus": torus,
            "a star": star,
            "two grids": two_grids,
            "as many lights, wires and corners as a grid, in two pieces": two_pieces,
            "2 × 8 lights": wires_of([list(range(1, 9)), list(range(9, 17))]),
        }.items():
            with self.subTest(name):
                self.expect_error(support.BOTH, manual(wires), Malformed)

    def test_grids_with_one_wrong_wire(self) -> None:
        """Every wire removed, every wrong one added, and every wire replaced by every wrong one."""
        for side in (2, 3, 4):
            wires = wires_of(rows_of(side))
            wrong = [pair for pair in combinations(range(1, side * side + 1), 2) if pair not in wires]
            for text in (manual([*wires, extra]) for extra in wrong):
                self.expect_error(1, text, Malformed)
            for gone in range(len(wires)):
                rest = wires[:gone] + wires[gone + 1 :]
                self.expect_error(1, manual(rest), Malformed)
                for extra in wrong:
                    self.expect_error(1, manual([*rest, extra]), Malformed)

    def test_random_grids(self) -> None:
        """The generator knows the middle, and where each light is after a random turn, flip and shift."""
        rng = random.Random(2026)
        outcomes = set()
        for _ in range(200):
            side = rng.randint(2, 9)
            ids = rng.sample(range(1000), side * side)
            rows = [ids[y * side : (y + 1) * side] for y in range(side)]
            text = shuffled_manual(wires_of(rows), rng)
            if side % 2:
                self.expect(1, text, rows[side // 2][side // 2])
            else:
                self.expect_error(1, text, NoAnswer)

            flip_x, flip_y, swap = (rng.choice((1, -1)), rng.choice((1, -1)), rng.random() < 0.5)
            shift_x, shift_y = rng.randint(-50, 50), rng.randint(-50, 50)
            places = {}
            for y, row in enumerate(rows):
                for x, light in enumerate(row):
                    across, down = (y, x) if swap else (x, y)
                    places[light] = (flip_x * across + shift_x, flip_y * down + shift_y)
            *chosen, wanted = rng.sample(ids, 4)
            anchors = {light: places[light] for light in chosen}
            (ax, ay), (bx, by), (cx, cy) = anchors.values()
            # Off the line of the anchors a light has two possible places.
            certain = (bx - ax) * (cy - ay) != (by - ay) * (cx - ax)
            if certain:
                self.expect_place(text, anchors, wanted, "{},{}".format(*places[wanted]))
            outcomes.add((side % 2, certain))
        self.assertEqual(len(outcomes), 4)

    def test_random_wirings(self) -> None:
        """Nearly grids and pure noise: the versions agree, also on part two with random anchors."""
        rng = random.Random(6)
        outcomes = set()
        for _ in range(1500):
            side = rng.randint(2, 4)
            wires = wires_of(rows_of(side))
            lights = range(1, side * side + 1)
            for _ in range(rng.choice((0, 0, 1, 2, 20))):
                wires[rng.randrange(len(wires))] = (rng.choice(lights), rng.choice(lights))
            text = shuffled_manual(wires, rng)
            self.expect_agreement(1, text)
            anchors = {light: (rng.randint(0, 1), rng.randint(0, 1)) for light in rng.sample(lights, 3)}
            wanted = rng.choice(lights)
            naive, reference = (
                Version(solve.__name__, partial(solve, anchors=anchors, wanted=wanted)).outcome(text)
                for solve in (part_two_naive, part_two)
            )
            self.assertTrue(same(naive, reference), text)
            outcomes.add(type(reference))
        self.assertEqual(outcomes, {str, NoAnswer, Malformed})
