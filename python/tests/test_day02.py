import random
from itertools import product

from aoc import data
from aoc.day02 import COLOURS, DAY, LAP
from aoc.errors import Malformed
from tests import support


class Day02Test(support.DayTest):
    day = DAY

    def test_examples(self) -> None:
        self.expect(1, data.example(2), 16)
        self.expect(2, data.example(2, 2), 32)
        for program, distance in {"roygbv": 11, "vbgyor": 30, "vvvvvv": 35}.items():
            self.expect(1, program, distance)
        for program, distance in {"vrvbvg": 33, "groovyyoyo": 55, "roygbv" * 3: 103}.items():
            self.expect(2, program, distance)

    def test_single_instructions(self) -> None:
        for program, distance in {"r": 6, "o": 1, "y": 2, "g": 3, "b": 4, "v": 5}.items():
            self.expect(support.BOTH, program, distance)

    def test_only_red(self) -> None:
        self.expect(support.BOTH, "rrrr", 24)

    def test_empty_program(self) -> None:
        for text in ("", "\n", " \t\r\n\f"):
            self.expect(support.BOTH, text, 0)

    def test_white_space_anywhere(self) -> None:
        self.expect(1, "\r\n o b\tb\fv\r\nb \n", 16)
        self.expect(2, "\r\n r y\tb\fr\r\nyb \n", 32)

    def test_malformed_programs(self) -> None:
        # Among them a vertical tab, NUL, a no-break space, a line separator and a combining accent.
        for character in ("x", "R", "1", "-", "\v", "\0", "\x1c", "\x85", "\xa0", "\u2028", "\u0301", "🟥"):
            for text in (character, f"ro{character}y"):
                self.expect_error(support.BOTH, text, Malformed)

    def test_every_short_program(self) -> None:
        for length in range(6):
            for program in product(COLOURS, repeat=length):
                self.expect_agreement(support.BOTH, "".join(program))

    def test_random_programs(self) -> None:
        rng = random.Random(2026)
        outcomes = set()
        for _ in range(300):
            # Few colours, so that part two often has gaps between them.
            letters = rng.sample(COLOURS, rng.randint(1, LAP))
            if rng.random() < 0.2:
                letters.append("x")
            text = "".join(rng.choices(letters, k=rng.randint(0, 200)))
            self.expect_agreement(support.BOTH, text)
            outcomes.add(type(DAY.parts[0].reference.outcome(text)))
        self.assertEqual(outcomes, {str, Malformed})

    def test_long_program(self) -> None:
        """Every version is linear, so none has to refuse it."""
        self.expect(1, "v" * 100_000, 599_999)
        self.expect(2, "vo" * 50_000, 599_995)
