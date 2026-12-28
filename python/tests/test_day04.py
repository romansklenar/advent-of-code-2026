import random

from aoc import data
from aoc.day04 import COLOURS, DAY
from aoc.errors import Malformed, NoAnswer
from tests import support


class Day04Test(support.DayTest):
    day = DAY

    def test_examples(self) -> None:
        self.expect(1, data.example(4), 16)
        self.expect(2, data.example(4, 2), 16)

    def test_single_barcodes(self) -> None:
        for barcode, length in {
            "rgbrgbrgbr": 3,
            "?rv": 2,
            "o??v???y": 5,
            "??bg?v??": 4,
            "??b?????": 1,
            "???": 1,
            "r": 1,
            "rg": 2,
        }.items():
            self.expect(support.BOTH, barcode, length)

    def test_an_illegible_colour_does_not_hide_a_conflict(self) -> None:
        for barcode, length in {"?rg": 2, "r?g": 3, "r?r?g": 3, "?r?r": 1, "r??g": 2, "r?????g": 4}.items():
            self.expect(support.BOTH, barcode, length)

    def test_a_list_as_long_as_the_barcode(self) -> None:
        self.expect(support.BOTH, "r" * 1200 + "g", 1201)

    def test_joined_lines(self) -> None:
        self.expect(1, "rg\nrg\nr", 5)
        self.expect(2, "rg\nrg\nr", 2)
        self.expect(1, "r\ng\n?\n", 3)
        self.expect(2, "r\ng\n?\n", 2)

    def test_no_barcodes(self) -> None:
        for text in ("", "\n", " \r\n\t\n"):
            self.expect(1, text, 0)
            self.expect_error(2, text, NoAnswer)

    def test_blanks_around_a_barcode(self) -> None:
        self.expect(support.BOTH, "\r\n \trgr \r\n\n", 2)

    def test_malformed(self) -> None:
        # Among them blanks inside a line, which do not separate barcodes, and blanks of other scripts.
        for line in ("rxg", "R", "r1", "r g", "r\tg", "r\rg", "? ?", "r\u00a0", "r\u2028g", "."):
            self.expect_error(support.BOTH, f"rg\n{line}\nb", Malformed)

    def test_random_documents(self) -> None:
        rng = random.Random(2026)
        kinds = set()
        shorter = 0
        for _ in range(1000):
            # Independent colours would nearly always need a list as long as the barcode, so print a short list, hide a
            # part of it and at times show a wrong colour.
            instructions = rng.choices(COLOURS[: rng.randint(1, 6)], k=rng.randint(1, 9))
            size = rng.randint(0, 60)
            legible, wrong = rng.choice((0.2, 0.5, 1)), rng.choice((0, 0, 0.03))
            printed = "".join(instructions) * size
            colours = [rng.choice(COLOURS) if rng.random() < wrong else colour for colour in printed[:size]]
            barcode = "".join(colour if rng.random() < legible else "?" for colour in colours)
            width = rng.randint(1, 20)
            text = "\n".join(barcode[start : start + width] for start in range(0, size, width))
            if rng.random() < 0.05:
                text += " x"
            self.expect_agreement(support.BOTH, text)
            outcome = DAY.parts[1].reference.outcome(text)
            kinds.add(type(outcome))
            shorter += isinstance(outcome, str) and 1 < int(outcome) < size
        self.assertEqual(kinds, {str, NoAnswer, Malformed})
        self.assertGreater(shorter, 500)
