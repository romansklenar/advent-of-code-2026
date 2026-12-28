import io
import subprocess
import sys
import unittest
from contextlib import redirect_stdout
from pathlib import Path
from unittest.mock import patch

from aoc import bench, data
from aoc.__main__ import main
from aoc.errors import AocError, Malformed, NoAnswer, Unsupported
from aoc.puzzle import DAY_NUMBERS, Day, Part, load_day
from aoc.text import lines_of_words, require_only, to_number, words
from tests import support


def failing(error: Exception) -> object:
    def solve(_: str) -> int:
        raise error

    return solve


class TextTest(unittest.TestCase):
    def test_words_and_lines(self) -> None:
        self.assertEqual(words("  a\tbc\r\n\nd "), ["a", "bc", "d"])
        self.assertEqual(words(" \r\n"), [])
        # Control characters separate words, but no other blank does.
        self.assertEqual(words("a\0b\u00a0c\u0085d\u2028e"), ["a", "b\u00a0c\u0085d\u2028e"])
        self.assertEqual(lines_of_words("a\rb\r\n \nc"), [["a", "b"], ["c"]])

    def test_numbers(self) -> None:
        self.assertEqual([to_number(word) for word in ("7", "+7", "-7", "007")], [7, 7, -7, 7])
        self.assertEqual(to_number("1" + "0" * 5000), 10**5000)
        for word in ("", "-", "+-7", "--7", "7x", "1_000", " 7", "٣", "²", "0x7", "7.0"):
            with self.subTest(word=word), self.assertRaises(Malformed):
                to_number(word)

    def test_allowed_characters(self) -> None:
        require_only("#.#", ".#")
        with self.assertRaisesRegex(Malformed, "'x'"):
            require_only("#.zx", ".#")


class DayTestTest(unittest.TestCase):
    """The checks themselves must fail when they should."""

    def check(self, naive: object, reference: object) -> support.DayTest:
        test = support.DayTest()
        test.day = Day(1, Part(naive=naive, reference=reference))  # type: ignore[arg-type,misc]
        return test

    def test_a_refusing_naive_version_does_not_pass_silently(self) -> None:
        test = self.check(failing(Unsupported("too large")), lambda _: 1)
        with self.assertRaises(AssertionError):
            test.expect(1, "", 1)
        with self.assertRaises(AssertionError):
            test.expect_agreement(1, "")
        test.expect(1, "", 1, naive_may_refuse=True)

    def test_only_the_naive_version_may_refuse(self) -> None:
        with self.assertRaises(AssertionError):
            self.check(lambda _: 1, failing(Unsupported(""))).expect(1, "", 1, naive_may_refuse=True)

    def test_different_outcomes_fail(self) -> None:
        pairs = [(lambda _: 2, lambda _: 1), (lambda _: 1, failing(NoAnswer(""))), *self.different_errors()]
        for naive, reference in pairs:
            with self.assertRaises(AssertionError):
                self.check(naive, reference).expect_agreement(1, "")

    def different_errors(self) -> list[tuple[object, object]]:
        return [
            (failing(NoAnswer("")), failing(Malformed(""))),
            (failing(ValueError("bug")), failing(ValueError("bug"))),
        ]

    def test_the_same_kind_of_error_agrees(self) -> None:
        test = self.check(failing(NoAnswer("x")), failing(NoAnswer("y")))
        test.expect_agreement(1, "")
        test.expect_error(1, "", NoAnswer)
        with self.assertRaises(AssertionError):
            test.expect_error(1, "", Malformed)


class CommandTest(unittest.TestCase):
    def run_quietly(self, *arguments: str) -> tuple[bool, str]:
        output = io.StringIO()
        with redirect_stdout(output):
            succeeded = main(list(arguments))
        return succeeded, output.getvalue()

    def bench_check(self, *versions: object, real: bool) -> bool:
        day = Day(1, Part(naive=versions[0], reference=versions[1]))  # type: ignore[arg-type]
        with patch.object(data, "real_input", return_value="x" if real else None), redirect_stdout(io.StringIO()):
            return bench.check([day])

    def test_unknown_days_and_versions_are_refused(self) -> None:
        for arguments in (["solve", "99"], ["bench", "--check", "0"], ["bench", "--one", "1", "3", "best"], []):
            with self.subTest(arguments), self.assertRaises(SystemExit), redirect_stdout(io.StringIO()):
                main(arguments)

    def test_startup_does_nothing(self) -> None:
        self.assertEqual(self.run_quietly("solve", "--startup"), (True, ""))

    def test_bench_check(self) -> None:
        no_answer: AocError = NoAnswer("")
        self.assertTrue(self.bench_check(lambda _: 1, lambda _: 1, real=True))
        self.assertFalse(self.bench_check(lambda _: 1, lambda _: 2, real=True))
        # Only an example may lack an answer, and crashes never agree.
        self.assertFalse(self.bench_check(failing(no_answer), failing(no_answer), real=True))
        self.assertTrue(self.bench_check(failing(no_answer), failing(no_answer), real=False))
        self.assertFalse(self.bench_check(failing(KeyError()), failing(KeyError()), real=False))


class RegistryTest(unittest.TestCase):
    def test_every_day_has_both_parts_except_the_last(self) -> None:
        self.assertEqual([len(load_day(number).parts) for number in DAY_NUMBERS], [2] * 11 + [1])
        self.assertEqual([load_day(number).number for number in DAY_NUMBERS], list(DAY_NUMBERS))

    def test_every_module_can_be_imported_first(self) -> None:
        """A day and its best version import each other."""
        for path in Path(bench.__file__).parent.glob("day*_best.py"):
            subprocess.run([sys.executable, "-c", f"import aoc.{path.stem}"], check=True)
