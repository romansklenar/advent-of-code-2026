import random

from aoc import data
from aoc.day07 import DAY
from aoc.errors import Malformed, NoAnswer, Unsupported
from tests import support


def name(number: int) -> str:
    """N followed by the digits as the letters A to J."""
    return "N" + "".join(chr(ord("A") + int(digit)) for digit in str(number))


def true_line(rng: random.Random, places: dict[str, tuple[int, int]]) -> str:
    one, other, start = (rng.choice(list(places)) for _ in range(3))
    (x, y), (other_x, other_y), (start_x, start_y) = places[one], places[other], places[start]
    twice_the_middle = (x + other_x, y + other_y)
    between = [place for place, (x_, y_) in places.items() if (2 * x_, 2 * y_) == twice_the_middle]
    if between and rng.random() < 0.7:
        return f"{between[0]} is between {one} and {other}"
    if rng.random() < 0.2:
        return f"{one} is at {x},{y}"
    return f"{one} is {x - start_x:+},{y - start_y:+} from {start}"


class Day07Test(support.DayTest):
    day = DAY

    def test_examples(self) -> None:
        self.expect(1, data.example(7), "10185,13797")
        self.expect_error(2, data.example(7), NoAnswer)
        self.expect(1, data.example(7, 2), "9,5")
        self.expect(2, data.example(7, 2), "10,7")

    def test_lines_read_backwards(self) -> None:
        self.expect(2, "A is at 5,5\nA is +2,-3 from X", "3,8")
        self.expect(2, "M is between A and X\nA is at 0,0\nM is at 3,-4", "6,-8")

    def test_locations_that_refer_to_each_other(self) -> None:
        cycle = "X is between Y and A\nY is between X and B\nA is at 0,0\n"
        self.expect(2, cycle + "B is at 3,-6", "1,-2")
        self.expect_error(2, cycle + "B is at 1,0", NoAnswer)  # a third

    def test_halves(self) -> None:
        half = "A is at 0,0\nB is at 1,3\nX is between A and B\n"
        self.expect_error(2, half, NoAnswer)
        self.expect_error(2, "X is between A and B\nA is at 0,0\nB is at 2,1", NoAnswer)
        self.expect_error(2, "X is between A and B\nA is at 0,0\nB is at 1,2", NoAnswer)
        self.expect(1, half + "D is at 2,4\nC is +1,1 from X\nX is between SHOVEL and D", "-1,-1")
        self.expect_error(2, "X is at 0,0\nX is between A and B\nA is at 0,0\nB is at 0,1", Malformed)

    def test_a_location_twice_in_a_line(self) -> None:
        self.expect(2, "X is between A and A\nA is at 1,2", "1,2")
        self.expect(2, "X is between X and A\nA is at 1,2", "1,2")
        self.expect(2, "X is +0,-0 from X\nX is at 1,2", "1,2")
        self.expect_error(2, "X is between X and X", NoAnswer)
        self.expect_error(2, "X is at 1,2\nA is +0,1 from A", Malformed)

    def test_missing_or_not_determined(self) -> None:
        for text in ("", " \r\n", "A is at 1,2", "X is 1,1 from A\nSHOVEL is 1,1 from A", "SHOVEL is between X and A"):
            self.expect_error(support.BOTH, text, NoAnswer)

    def test_repeated_descriptions(self) -> None:
        self.expect(2, "X is at 1,2\nX is at +1,2\nX is +1,1 from A\nA is at 0,1", "1,2")
        self.expect_error(2, "X is at 1,2\nX is at 1,3", Malformed)
        # Also far from the wanted location, and when that one is missing.
        contradiction = "A is +1,0 from B\nB is +1,0 from C\nC is +1,0 from A\n"
        self.expect_error(support.BOTH, contradiction + "X is at 1,2", Malformed)

    def test_blanks_and_signs(self) -> None:
        self.expect(2, "\r\n\tX  is at\t+007,-0 \r\n\r\n", "7,0")

    def test_malformed_lines(self) -> None:
        for line in (
            "A", "A is at", "A is at 1", "A is at 1,2,3", "A is at 1, 2", "A is at 1,", "A is at 1.0,2",
            "A is at 1_0,2", "A is at ٤,2", "A is at 1,2 B", "a is at 1,2", "A1 is at 1,2", "É is at 1,2",
            "x is at 1,2", "A is 1,2 from y",
            "A was at 1,2", "A is 1 from B", "A is 1,2 from b", "A is 1,2 to B", "A is between B",
            "A is between B or C", "A is between B and c", "A is\u00a0at 1,2",
        ):  # fmt: skip
            with self.subTest(line=line):
                self.expect_error(support.BOTH, f"X is at 1,2\nSHOVEL is at 1,2\n{line}", Malformed)

    def test_numbers_beyond_64_bits(self) -> None:
        huge = 10**5000
        self.expect(2, f"X is {huge},-1 from A\nA is at 1,{-huge}", f"{huge + 1},{-huge - 1}")
        # Each location is twice as far from O as the one before.
        links = "\n".join(["O is at 0,0", *(f"{name(i)} is between O and {name(i + 1)}" for i in range(200))])
        self.expect(2, f"{links}\n{name(0)} is at 1,-3\nX is 0,0 from {name(200)}", f"{2**200},{-3 * 2**200}")
        self.expect(2, f"{links}\n{name(200)} is at {2**200},0\nX is 0,0 from {name(0)}", "1,0")
        self.expect_error(2, f"{links}\n{name(200)} is at 1,0\nX is 0,0 from {name(0)}", NoAnswer)

    def test_long_chains(self) -> None:
        """Quadratic work would take minutes here, and a recursion would crash. The naive version refuses."""
        length = 10_000
        links = [f"{name(i)} is +1,-2 from {name(i + 1)}" for i in range(length)]
        ends = [f"X is 0,0 from {name(0)}", f"{name(length)} is at 0,0"]
        repeated = [f"{name(0)} is {length},{-2 * length} from {name(length)}"] * length
        shuffled = links + ends
        random.Random(7).shuffle(shuffled)
        # In reverse, each solution mentions the location solved next, so all of them are stale until the end.
        reverse = links[::-1]
        for lines in (links + ends, ends + reverse, reverse + ends, shuffled, reverse + repeated + ends):
            self.expect(2, "\n".join(lines), f"{length},{-2 * length}", naive_may_refuse=True)
        lie = f"{name(0)} is 0,0 from {name(length)}"
        self.expect_error(2, "\n".join([*reverse, lie, *ends]), Malformed, naive_may_refuse=True)

    def test_locations_that_depend_on_too_many_others(self) -> None:
        rng = random.Random(7)
        for lines, kind in ((200, NoAnswer), (1000, Unsupported)):
            names = [name(number) for number in range(lines)]
            text = "\n".join(f"{one} is between {rng.choice(names)} and {rng.choice(names)}" for one in names)
            for part in support.BOTH:
                self.assertIsInstance(self.outcome(part, text), kind)

    def test_random_maps(self) -> None:
        """Instructions made from hidden places, some with a false line: without one, an answer must be the place.
        The places are close together, so that some are halfway between others."""
        rng = random.Random(2026)
        outcomes = set()
        for _ in range(1500):
            names = ["X", "SHOVEL", *map(name, range(rng.randint(1, 8)))]
            places = {place: (rng.randint(-2, 2), rng.randint(-2, 2)) for place in names}
            lines = [true_line(rng, places) for _ in range(rng.randint(1, 2 * len(names)))]
            honest = rng.random() < 0.7
            if not honest:
                lines.insert(rng.randint(0, len(lines)), f"{rng.choice(names)} is at {rng.randint(-2, 2)},3")
            text = "\n".join(lines)
            self.expect_agreement(support.BOTH, text)
            for part, wanted in ((1, "SHOVEL"), (2, "X")):
                outcome = self.outcome(part, text)
                outcomes.add(type(outcome))
                if honest:
                    self.assertNotIsInstance(outcome, Malformed)
                    if isinstance(outcome, str):
                        self.assertEqual(outcome, "{},{}".format(*places[wanted]))
        self.assertEqual(outcomes, {str, NoAnswer, Malformed})
