"""Days, their parts and the versions of a part, for `solve`, `bench` and the tests."""

from collections.abc import Callable
from importlib import import_module

from aoc import data
from aoc.errors import AocError, Unsupported

type Solver = Callable[[str], int | str]
type Outcome = str | AocError | Exception
"""The answer as text, the error that a solution may raise, or any other exception, which is a bug."""

DAY_NUMBERS = range(1, 13)


class Version:
    """One implementation of a part: "naive", "reference" or "best"."""

    def __init__(self, name: str, solve: Solver) -> None:
        self.name = name
        self.solve = solve

    def outcome(self, text: str) -> Outcome:
        try:
            return str(self.solve(text))
        except Exception as error:  # a crash is reported as such, with the version's name
            return error


class Part:
    """`reference` is what `solve` runs and the "same algorithm" benchmark measures; `naive` is the oracle for
    the others. `example` is the one (`NN.txt` is 0, `NN-P.txt` is P) that stands in for a missing real input."""

    def __init__(
        self, reference: Solver, naive: Solver | None = None, best: Solver | None = None, example: int = 0
    ) -> None:
        solvers = {"naive": naive, "reference": reference, "best": best}
        self.versions = [Version(name, solve) for name, solve in solvers.items() if solve]
        self.example = example

    @property
    def reference(self) -> Version:
        return next(version for version in self.versions if version.name == "reference")

    def outcomes(self, text: str) -> dict[str, Outcome]:
        """Every version's outcome by its name. A naive version may refuse an input that would take it too long
        (`Unsupported`); it is then left out. No other version may abstain."""
        outcomes = {version.name: version.outcome(text) for version in self.versions}
        if isinstance(outcomes.get("naive"), Unsupported):
            del outcomes["naive"]
        return outcomes


class Day:
    def __init__(self, number: int, *parts: Part) -> None:
        self.number = number
        self.parts = parts

    def bench_input(self, part: Part) -> str:
        """The real input, else the part's example (CI has no real inputs)."""
        return data.real_input(self.number) or data.example(self.number, part.example)


def load_day(number: int) -> Day:
    """Imports only this day, so that the cold time of one day does not pay for the others."""
    day = import_module(f"aoc.day{number:02}").DAY
    assert isinstance(day, Day)
    return day


def same(one: Outcome, other: Outcome) -> bool:
    """The same answer, or the same kind of error; a crash equals nothing, not even the same crash."""
    if isinstance(one, AocError):
        return type(one) is type(other)
    return isinstance(one, str) and one == other


def describe(outcome: Outcome) -> str:
    match outcome:
        case str():
            return outcome
        case AocError():
            return f"{outcome.kind}: {outcome}"
        case _:
            return f"crashed: {outcome!r}"
