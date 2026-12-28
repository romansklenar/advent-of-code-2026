import random

from aoc import data
from aoc.day01 import DAY
from aoc.errors import Malformed, NoAnswer
from tests import support


class Day01Test(support.DayTest):
    day = DAY

    def test_example(self) -> None:
        self.expect(1, data.example(1), 186276)
        self.expect(2, data.example(1), 193050)

    def test_ties_go_to_the_smaller_number(self) -> None:
        # Neither the order in the list nor the order as text ("10" < "9") decides.
        self.expect(support.BOTH, "10 9 8 -7", -7 * 8 * 9)

    def test_ties_for_the_third_place_only(self) -> None:
        self.expect(1, "5 5 5 6 6 10 9", 5 * 6 * 9)
        self.expect(2, "5 6 6 10 10 10 9 9 9", 5 * 6 * 9)

    def test_fewer_than_three_distinct_ids(self) -> None:
        for text in ("", " \r\n", "1 2 1 2", "7 +7 007"):
            self.expect_error(support.BOTH, text, NoAnswer)

    def test_blanks_and_signs(self) -> None:
        self.expect(support.BOTH, "\r\n 2\t+3\r\n\n-5 ", -30)

    def test_malformed_ids(self) -> None:
        for word in ("x", "4.0", "1_000", "٤", "4,"):
            self.expect_error(support.BOTH, f"1 2 3 {word}", Malformed)
        # Bad input is reported even when there are too few IDs.
        self.expect_error(support.BOTH, "1 x", Malformed)

    def test_numbers_beyond_64_bits(self) -> None:
        huge = 10**30
        self.expect(support.BOTH, f"{huge} {huge + 1} {huge + 2}", huge * (huge + 1) * (huge + 2))
        self.expect(support.BOTH, f"{huge} {huge + 1} 0", 0)

    def test_random_lists(self) -> None:
        rng = random.Random(2026)
        outcomes = set()
        for _ in range(500):
            # Few different IDs, so that ties are common and some lists have fewer than three.
            text = "\n".join(str(rng.randint(-6, 6)) for _ in range(rng.randint(0, 30)))
            self.expect_agreement(support.BOTH, text)
            outcomes.add(type(DAY.parts[0].reference.outcome(text)))
        self.assertEqual(outcomes, {str, NoAnswer})
