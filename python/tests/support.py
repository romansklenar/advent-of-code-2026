"""What every day's tests share. Import the module, not the class: unittest would run `DayTest` itself too."""

import unittest
from typing import ClassVar

from aoc import data
from aoc.errors import AocError, Unsupported
from aoc.puzzle import Day, Outcome, describe, same

BOTH = (1, 2)


class DayTest(unittest.TestCase):
    """Each check runs every version of a part, or of `BOTH`. Only the naive version may refuse an input as
    unsupported, and only where the test says so (`naive_may_refuse`): otherwise nothing would be compared."""

    day: ClassVar[Day]

    def expect(
        self, parts: int | tuple[int, ...], text: str, answer: int | str, *, naive_may_refuse: bool = False
    ) -> None:
        """Every version gives this answer."""
        self._check(parts, text, str(answer), naive_may_refuse=naive_may_refuse)

    def expect_error(
        self, parts: int | tuple[int, ...], text: str, kind: type[AocError], *, naive_may_refuse: bool = False
    ) -> None:
        """Every version fails with this kind of error."""
        self._check(parts, text, kind(), naive_may_refuse=naive_may_refuse)

    def expect_agreement(self, parts: int | tuple[int, ...], text: str) -> None:
        """Every version gives the same answer or the same kind of error."""
        self._check(parts, text, None, naive_may_refuse=False)

    def outcome(self, part: int, text: str) -> Outcome:
        """What the reference gives, for tests that count the kinds of outcomes they reach."""
        return self.day.parts[part - 1].reference.outcome(text)

    def _check(
        self, parts: int | tuple[int, ...], text: str, wanted: Outcome | None, *, naive_may_refuse: bool
    ) -> None:
        for number in (parts,) if isinstance(parts, int) else parts:
            expected = wanted
            for version in self.day.parts[number - 1].versions:
                outcome = version.outcome(text)
                if naive_may_refuse and version.name == "naive" and isinstance(outcome, Unsupported):
                    continue
                if expected is None:
                    expected = outcome
                if not same(expected, outcome):
                    self.fail(
                        f"part {number} {version.name} on {text[:60]!r}: "
                        f"{describe(outcome)!r} instead of {describe(expected)!r}"
                    )

    def test_accepted_answers(self) -> None:
        """Every version gives the accepted answer on the real input, or it is a naive one that refuses it.
        Failures show neither the input nor the answers."""
        text = data.real_input(self.day.number)
        answers = {part: data.accepted_answer(self.day.number, part) for part in BOTH}
        if text is None or not any(answers.values()):
            self.skipTest("no real input or no accepted answers here")
        for number, part in enumerate(self.day.parts, 1):
            accepted = answers[number]
            if accepted is None:
                continue
            for name, outcome in part.outcomes(text).items():
                self.assertTrue(outcome == accepted, f"part {number} {name}: not the accepted answer")
