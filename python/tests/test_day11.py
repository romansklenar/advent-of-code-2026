import random
from collections import Counter

from aoc import data
from aoc.day11 import DAY, part_two, part_two_naive
from aoc.errors import Malformed, Unsupported
from tests import support

ITEM = 2026


def run(program: list[tuple[str, int, str, int]], acc: int) -> int:
    """The machine once more, without the parser: the oracle for the random programs."""
    for operator, number, relation, limit in program:
        if (relation == "<" and acc >= limit) or (relation == ">" and acc <= limit):
            continue
        acc = acc + number if operator == "+" else number - acc
    return acc


def as_text(program: list[tuple[str, int, str, int]]) -> str:
    lines = []
    for operator, number, relation, limit in program:
        line = f"acc = acc + {number}" if operator == "+" else f"acc = {number} - acc"
        lines.append(f"{line} if acc {relation} {limit}" if relation else line)
    return "\n".join(lines)


def random_program(rng: random.Random, lines: int, spread: int) -> list[tuple[str, int, str, int]]:
    """Numbers that keep the accumulator near the item, so that the conditions matter."""
    program = []
    for _ in range(lines):
        operator = rng.choice("+-")
        centre = 0 if operator == "+" else 2 * ITEM
        number = centre + rng.randint(-spread, spread)
        program.append((operator, number, rng.choice(["<", ">", ""]), ITEM + rng.randint(-spread, spread)))
    return program


class Day11Test(support.DayTest):
    day = DAY

    def test_example(self) -> None:
        self.expect(1, data.example(11), 3545)
        self.expect(2, data.example(11), 40)

    def test_empty_program(self) -> None:
        for text in ("", " \r\n\n"):
            self.expect(1, text, ITEM)
            self.expect(2, text, 1)

    def test_part_one_by_hand(self) -> None:
        self.expect(1, "acc = acc + -3", 2023)
        self.expect(1, "acc = 93 - acc", -1933)
        # 2026 -> 2036 -> (not below 2036) -> -2036 -> -2035 -> (not above -2035)
        program = """acc = acc + 10 if acc < 2027
                     acc = acc + 10 if acc < 2036
                     acc = 0 - acc if acc > 2035
                     acc = acc + 1 if acc < 0
                     acc = 7 - acc if acc > -2035"""
        self.expect(1, program, -2035)

    def test_conditions_are_strict(self) -> None:
        for condition, answer in (("< 2026", 2026), ("< 2027", 2027), ("> 2026", 2026), ("> 2025", 2027)):
            self.expect(1, f"acc = acc + 1 if acc {condition}", answer)

    def test_number_of_starts(self) -> None:
        for line, starts in (
            ("acc = acc + 5", 1),
            ("acc = 5 - acc", 1),
            ("acc = 0 - acc if acc < 0", 2),  # 2026 and -2026
            ("acc = 0 - acc if acc > 0", 0),  # 2026 leaves, and -2026 stays
            ("acc = acc + 1 if acc < 2026", 2),  # 2025 joins 2026
            ("acc = acc + 1 if acc < 2025", 1),  # 2025 stays
            ("acc = acc + 1 if acc > 2025", 0),  # 2026 leaves, and 2025 stays
            ("acc = acc + -1 if acc > 2026", 2),  # 2027 joins 2026
            ("acc = acc + -1 if acc > 2027", 1),  # 2027 stays
        ):
            with self.subTest(line):
                self.expect(2, line, starts)

    def test_starts_that_double(self) -> None:
        # Backwards, every line adds the starts 2^k further down: 2^40 of them, side by side.
        joining = [f"acc = acc + {2**k} if acc < {ITEM - 2**k + 1}" for k in range(40)]
        self.expect(2, "\n".join(reversed(joining)), 2**40)

    def test_naive_limit(self) -> None:
        # The same with every second start missing, so that the ranges cannot join.
        text = "\n".join(f"acc = acc + {2**k} if acc < {ITEM - 2**k + 1}" for k in range(10, 0, -1))
        self.expect(2, text, 2**10)
        self.assertEqual(part_two_naive(text, max_ranges=2**10), 2**10)
        with self.assertRaises(Unsupported):
            part_two_naive(text, max_ranges=2**10 - 1)
        text = "\n".join(f"acc = acc + {2**k} if acc < {ITEM - 2**k + 1}" for k in range(60, 0, -1))
        self.expect(2, text, 2**60, naive_may_refuse=True)

    def test_blanks_and_signs(self) -> None:
        self.expect(1, "\r\n acc\t=  acc + +5\r\n\r\nacc = -1 - acc if acc < +2032 ", -2032)
        self.expect(2, data.example(11).replace("\n", " \r\n\r\n"), 40)

    def test_malformed_lines(self) -> None:
        for line in (
            "acc",
            "acc = acc",
            "acc = acc + ",
            "acc = acc - 5",
            "acc = 5 + acc",
            "acc = 5 - 5",
            "acc = acc + acc",
            "acc = acc * 5",
            "acc == acc + 5",
            "abc = acc + 5",
            "ACC = acc + 5",
            "acc=acc+5",
            "acc = acc + 5 6",
            "acc = acc + 5 acc = acc + 5",
            "acc = acc + 1_000",
            "acc = acc + 1.5",
            "acc = ٤ - acc",
            "acc\u00a0= acc + 5",
            "acc = acc + 5 if",
            "acc = acc + 5 if acc",
            "acc = acc + 5 if acc <",
            "acc = acc + 5 if acc <= 7",
            "acc = acc + 5 if acc = 7",
            "acc = acc + 5 if 7 < acc",
            "acc = acc + 5 if acc < x",
            "acc = acc + 5 if acc < 7 8",
            "acc = acc + 5 when acc < 7",
            "acc = x - acc if acc < 7",
        ):
            with self.subTest(line):
                self.expect_error(support.BOTH, line, Malformed)
                self.expect_error(support.BOTH, f"acc = acc + 1\n{line}\nacc = acc + 1", Malformed)

    def test_numbers_beyond_64_bits(self) -> None:
        huge = 10**30
        self.expect(1, f"acc = acc + {huge}\nacc = {huge} - acc if acc > {huge}", -ITEM)
        self.expect(2, f"acc = acc + {huge}\nacc = acc + {-huge}", 1)
        self.expect(2, f"acc = {huge} - acc if acc < {-huge}", 1)
        self.expect(2, f"acc = {-huge} - acc if acc < {-huge}", 2)
        # The ends of 64 bits, where the other ports differ.
        self.expect(2, f"acc = acc + 1 if acc > {2**63 - 1}\nacc = acc + 1 if acc < {-(2**63)}", 1)

    def test_random_programs_against_every_start(self) -> None:
        rng = random.Random(2026)
        seen = Counter[int]()
        for _ in range(300):
            program = random_program(rng, rng.randint(1, 7), 12)
            text = as_text(program)
            self.expect(1, text, run(program, ITEM))
            # Every line keeps the value within 12 of the item, or mirrors it there: farther starts cannot end at it.
            near = 13 * (len(program) + 1)
            starts = [*range(ITEM - near, ITEM + near + 1)]
            count = sum(run(program, start) == ITEM for start in starts)
            self.expect(2, text, count)
            seen[count] += 1
        self.assertLessEqual({0, 1, 2, 3, 4}, set(seen))

    def test_random_long_programs(self) -> None:
        rng = random.Random(11)
        answers = Counter[int]()
        for _ in range(200):
            program = random_program(rng, rng.randint(10, 40), rng.choice([50, 1000, 10**20]))
            # A last line that brings the item back to itself: otherwise most programs have no start at all.
            program.append(("+", ITEM - run(program, ITEM), "", 0))
            self.expect_agreement(2, as_text(program))
            answers[part_two(as_text(program))] += 1
        self.assertGreaterEqual(min(answers), 1)
        self.assertGreaterEqual(len(answers), 8)
