import random
import time

from aoc import data
from aoc.day08 import DAY, letter_at
from aoc.errors import Malformed, NoAnswer, Unsupported
from tests import support

PART_TWO_SHIFT = 10**14


def notes(seed: str, start: int | str, length: int | str) -> str:
    return f"Seed: {seed}\nPassword start: {start}\nPassword length: {length}\n"


def grow(seed: str, steps: int) -> str:
    for step in range(1, steps + 1):
        seed += "".join(reversed(seed[step - 1 : 2 * step - 1]))
    return seed


class Day08Test(support.DayTest):
    day = DAY

    def test_example(self) -> None:
        self.expect(1, data.example(8), "dceacbed")
        self.expect(2, data.example(8), "edebcaac")

    def test_first_steps(self) -> None:
        self.expect(1, notes("abcde", 1, 20), "abcdeacbedccaedebcae")
        self.expect(1, notes("ab", 1, 8), "abaabbaa")

    def test_password_inside_the_seed(self) -> None:
        self.expect(1, notes("qwertz", 2, 3), "wer")
        self.expect(1, notes("qwertz", 6, 1), "z")
        self.expect(1, notes("qwertz", 6, 2), "zq")

    def test_every_letter_of_a_built_string(self) -> None:
        for seed in ("ab", "xyz", "abcde", "abcdefghijklmnopqrstuvwxyz"):
            grown = grow(seed, 100)
            traced = "".join(letter_at(position, seed) for position in range(1, len(grown) + 1))
            self.assertEqual(traced, grown)

    def test_across_the_border_of_two_far_steps(self) -> None:
        seed = "abcdefg"
        for step in (14_142_136, 14_500_000):
            last = len(seed) + step * (step + 1) // 2
            self.expect_agreement(2, notes(seed, last - PART_TWO_SHIFT - 3, 8))

    def test_positions_beyond_64_bits(self) -> None:
        # The letters around the end of a step mirror the ones it copied, 2 * step - 1 back to step.
        seed = "abcdefg"
        for step in (2**32, 10**150, 10**400):
            last = len(seed) + step * (step + 1) // 2
            copied = "".join(letter_at(position, seed) for position in range(step + 4, step - 1, -1))
            next_copied = "".join(letter_at(position, seed) for position in range(2 * step + 1, 2 * step - 2, -1))
            text = notes(seed, last - 4, 8)
            self.expect(1, text, copied + next_copied, naive_may_refuse=True)
            text = notes(seed, last - 4 - PART_TWO_SHIFT, 8)
            self.expect(2, text, copied + next_copied, naive_may_refuse=True)

    def test_seed_of_one_letter(self) -> None:
        self.expect(1, notes("x", 1, 2), "xx")
        self.expect(1, notes("x", 2, 1), "x")
        self.expect_error(1, notes("x", 2, 2), NoAnswer)
        self.expect_error(1, notes("x", 3, 1), NoAnswer)
        self.expect_error(1, notes("x", 10**30, 1), NoAnswer)
        self.expect_error(2, notes("x", 1, 1), NoAnswer)

    def test_empty_password(self) -> None:
        for seed in ("x", "abc"):
            for start in (1, 3, 10**30):
                self.expect(support.BOTH, notes(seed, start, 0), "")

    def test_order_of_lines_and_blanks(self) -> None:
        self.expect(1, "\r\n Password length:\t+2\r\n\r\nSeed: abc\r\nPassword start: 03", "ca")

    def test_letters_of_a_seed(self) -> None:
        self.expect(1, notes("aBc", 1, 4), "aBca")
        for seed in ("ab1", "a_b", "a-b", "é", "ab٤", "a b", ""):
            self.expect_error(support.BOTH, notes(seed, 1, 1), Malformed)

    def test_malformed_lines(self) -> None:
        seed, start, length = notes("abc", 1, 1).splitlines()
        for lines in (
            [],
            [start, length],
            [seed, length],
            [seed, start],
            [seed, seed, start, length],
            [seed, start, start],
            [seed, start, length, "Salt: 1"],
            [seed.lower(), start, length],
            ["Seed:abc", start, length],
            [seed, start, "Password length:"],
            [f"{seed} {start} {length}"],
        ):
            self.expect_error(support.BOTH, "\n".join(lines), Malformed)

    def test_malformed_numbers(self) -> None:
        for start in (0, -1, "x", "1.0", "1_0", "٤"):
            self.expect_error(support.BOTH, notes("abc", start, 1), Malformed)
        for length in (-1, "x", "1_0"):
            self.expect_error(support.BOTH, notes("abc", 1, length), Malformed)
        # Malformed comes before the limit, and before a seed that is too short.
        self.expect_error(support.BOTH, notes("abc", 0, 10**30), Malformed)
        self.expect_error(support.BOTH, notes("x", 0, 5), Malformed)

    def test_longest_password(self) -> None:
        # With a seed of one letter, so that the longest password allowed takes no time.
        self.expect_error(support.BOTH, notes("x", 1, 2**20), NoAnswer)
        self.expect_error(support.BOTH, notes("x", 1, 2**20 + 1), Unsupported)
        self.expect_error(support.BOTH, notes("abc", 1, 10**300), Unsupported)

    def test_naive_versions_refuse_a_long_string(self) -> None:
        for part, start in ((0, 2**25 + 1), (1, 10**15)):
            naive, reference = DAY.parts[part].versions
            self.assertIsInstance(naive.outcome(notes("abc", start, 1)), Unsupported)
            self.assertIsInstance(reference.outcome(notes("abc", start, 1)), str)
            # At once, before a million huge positions are listed.
            begin = time.process_time()
            self.assertIsInstance(naive.outcome(notes("abc", 10**300, 2**20)), Unsupported)
            self.assertLess(time.process_time() - begin, 0.02)

    def test_random_passwords(self) -> None:
        rng = random.Random(2026)
        outcomes = set()
        for count in range(500):
            seed = "".join(rng.choices("abcdefgh", k=rng.randint(1, 8)))
            text = notes(seed, rng.randint(1, 3000), rng.randint(0, 40))
            self.expect_agreement(1, text)
            outcomes.add(type(DAY.parts[0].reference.outcome(text)))
            if count % 25 == 0:
                self.expect_agreement(2, notes(seed, rng.randint(1, 10**13), rng.randint(0, 40)))
        self.assertEqual(outcomes, {str, NoAnswer})
