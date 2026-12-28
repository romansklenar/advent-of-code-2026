import random

from aoc import data
from aoc.day05 import DAY, LONGEST_REPLACEMENT, NAIVE_BUTTONS, part_one
from aoc.errors import Malformed, Unsupported
from tests import support


class Day05Test(support.DayTest):
    day = DAY

    def expect_numbers(self, part: int, text: str, numbers: set[int]) -> None:
        """These numbers can be reached, besides 0."""
        self.expect(part, text, sum(numbers))

    def test_example(self) -> None:
        self.expect(1, data.example(5), 4268)
        self.expect(2, data.example(5), 35332647)

    def test_every_kind_of_button(self) -> None:
        self.expect_numbers(1, "[3]", {3, 33, 333})
        self.expect_numbers(1, "[123] [*11]", {123, 1353, 14883, 123123, 1354353, 1353123, 123123123})
        self.expect_numbers(1, "[118] [/7]", {118, 16, 2, 118118, 16874, 16118, 118118118})
        self.expect_numbers(1, "[101] [1->8]", {101, 808, 101101, 808808, 808101, 101101101})
        self.expect_numbers(1, "[123] [oct]", {123, 173, 255, 123123, 360363, 173123, 123123123})
        self.expect_numbers(1, "[26] [bksp]", {26, 2, 2626, 262, 226, 262626})

    def test_buttons_on_zero(self) -> None:
        self.expect(support.BOTH, "[0] [*11] [/7] [oct] [bksp] [1->8]", 0)
        self.expect(support.BOTH, "[0->8]", 8)

    def test_replacement_from_left_to_right_without_overlaps(self) -> None:
        self.expect_numbers(1, "[111] [11->2]", {111, 21, 111111, 222, 21111, 111111111})
        self.expect_numbers(2, "[111] [11->2]", {111, 21})

    def test_leading_zeros_of_an_operand_count(self) -> None:
        self.expect_numbers(1, "[05]", {5, 505, 50505})
        self.expect_numbers(1, "[101] [01->5]", {101, 15, 101101, 1515, 15101, 101101101})
        self.expect_numbers(1, "[12] [2->05]", {12, 105, 1212, 105105, 10512, 121212})
        self.expect_numbers(1, "[9] [*02] [/03]", {9, 99, 999, 18, 189, 198, 36, 3, 39, 33, 6, 1})

    def test_leading_zeros_of_a_result_vanish(self) -> None:
        self.expect_numbers(1, "[100] [1->0]", {100, 100100, 100100100})
        # So "00007" fits on four digits.
        self.expect_numbers(2, "[1] [1->00007]", {1, 11, 111, 1111, 7, 71, 711, 7111})

    def test_only_part_two_has_a_limit(self) -> None:
        self.expect_numbers(1, "[12]", {12, 1212, 121212})
        self.expect_numbers(2, "[12]", {12, 1212})
        # Three presses reach 2 through a number of five digits.
        self.expect_numbers(1, "[60000] [/30000]", {60000, 2, 6000060000, 600006000060000, 200002, 260000})
        self.expect(2, "[60000] [/30000]", 0)
        self.expect(2, "[9999]", 9999)
        self.expect(2, "[10000]", 0)
        self.expect_numbers(2, "[4096] [*2]", {4096, 8192})

    def test_blanks_between_buttons(self) -> None:
        self.expect(support.BOTH, "", 0)
        self.expect(support.BOTH, " \r\n", 0)
        self.expect_numbers(1, "\r\n[1]\t[1]\r\n\n [*2] ", {1, 11, 2, 111, 22, 21, 4})

    def test_malformed_buttons(self) -> None:
        for word in (
            *("9", "[", "]", "[]", "[9", "9]", "[12", "12]", "[1][2]", "[1]\u00a0[2]", "x[1]", "[1 2]", "[[1]]"),
            *("[x]", "[OCT]", "[+9]", "[-9]", "[*+9]", "[*-9]", "[/-9]", "[*]", "[/]", "[1_0]", "[٤]", "[*٤]"),
            *("[/0]", "[/00]", "[->]", "[1->]", "[->1]", "[1->2->3]", "[1->-2]", "[+1->2]", "[1-2]", "[1->x]"),
        ):
            with self.subTest(word):
                self.expect_error(support.BOTH, f"[1] {word}", Malformed)

    def test_numbers_beyond_64_bits(self) -> None:
        nines = 10**20 - 1
        self.expect_numbers(1, f"[{nines}]", {nines, 10**40 - 1, 10**60 - 1})
        self.expect(2, f"[{nines}]", 0)
        n = 10**18
        self.expect_numbers(1, f"[1] [*{n}]", {1, 11, 111, n, n * n, 10 * n + 1, 11 * n})
        self.expect_numbers(2, f"[1] [*{n}] [/{n}]", {1, 11, 111, 1111})

    def test_very_long_numbers(self) -> None:
        length = 20_000
        ones = 10**length // 9
        self.expect(1, f"[{ones}]", ones + 10 ** (2 * length) // 9 + 10 ** (3 * length) // 9, naive_may_refuse=True)
        self.expect(2, f"[1] [*{ones}] [/{ones}]", 1 + 11 + 111 + 1111 + 0, naive_may_refuse=True)

    def test_very_long_replacements(self) -> None:
        longest = "0" * (LONGEST_REPLACEMENT - 1) + "7"
        self.expect(support.BOTH, f"[0->{longest}]", 7, naive_may_refuse=True)
        self.expect_error(support.BOTH, f"[0->{longest}0]", Unsupported, naive_may_refuse=True)
        # Pressed three times, the replacement by ones would give as many digits as its length squared.
        for text in (f"[1] [1->{longest}0]", f"[1] [1->{'1' * 5_000}]"):
            self.expect_error(1, text, Unsupported, naive_may_refuse=True)
        # On four digits most of these results are too big, but none is too long to compute.
        self.expect(2, f"[1] [1->{'1' * 2_000}]", 1 + 11 + 111 + 1111, naive_may_refuse=True)

    def test_replacement_that_does_not_lengthen_a_very_long_number(self) -> None:
        length = 2 * LONGEST_REPLACEMENT
        ones, twos = "1" * length, "2" * length
        numbers = [ones, twos, ones * 2, twos * 2, twos + ones, ones * 3]
        self.expect(1, f"[{ones}] [1->2]", sum(map(int, numbers)), naive_may_refuse=True)

    def test_part_one_gives_up_on_too_many_numbers(self) -> None:
        # The buttons 1 to 9 reach nine numbers with the first press, 81 with the second and 729 with the third.
        text = " ".join(f"[{digit}]" for digit in range(1, 10))
        everything = sum(number for number in range(1000) if "0" not in str(number))
        self.expect(1, text, everything)
        self.assertEqual(part_one(text, limit=729), everything)
        with self.assertRaises(Unsupported):
            part_one(text, limit=728)
        many = " ".join(f"[{number}]" for number in range(100, 300))
        self.expect_error(1, many, Unsupported, naive_may_refuse=True)

    def test_naive_refuses_many_buttons(self) -> None:
        self.expect(support.BOTH, "[*2] " * (NAIVE_BUTTONS + 1), 0, naive_may_refuse=True)

    def test_random_buttons(self) -> None:
        rng = random.Random(2026)

        def number() -> str:
            # Few different digits, so that replacements often match.
            return "".join(rng.choices("0123", k=rng.choice((1, 1, 1, 2, 3))))

        def button() -> str:
            kinds = ("[{}]", "[{}]", "[*{}]", "[/{}]", "[{}->{}]", "[{}->{}]", "[oct]", "[bksp]")
            return rng.choice(kinds).format(number(), number())

        outcomes = set()
        for _ in range(1_000):
            text = " ".join(button() for _ in range(rng.randint(1, 6)))
            self.expect_agreement(support.BOTH, text)
            outcomes.add(type(self.outcome(1, text)))
        self.assertEqual(outcomes, {str, Malformed})
