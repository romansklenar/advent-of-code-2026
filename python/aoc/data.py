"""The puzzle data every language shares: `AOC_DATA`, else `data/` of this repository."""

import os
from functools import cache


@cache
def _directory() -> str:
    """Fails when there are no examples, so that a wrong path cannot silently skip the accepted answers."""
    default = os.path.join(os.path.dirname(__file__), "..", "..", "data")
    directory = os.environ.get("AOC_DATA", default)
    if not os.path.exists(os.path.join(directory, "examples", "01.txt")):
        raise SystemExit(f"no puzzle data in {directory}; set AOC_DATA")
    return directory


def _read(path: str) -> str | None:
    try:
        # newline="" keeps a "\r" as it is: the parsers decide what it means. A byte that is not UTF-8 becomes a
        # character that no puzzle knows, so the parsers refuse it too.
        with open(os.path.join(_directory(), path), encoding="utf-8", errors="surrogateescape", newline="") as file:
            return file.read()
    except FileNotFoundError:
        return None


def real_input(day: int) -> str | None:
    """None when it is missing or blank (inputs are gitignored)."""
    text = _read(f"inputs/{day:02}.txt")
    return text if text and text.strip() else None


def example(day: int, extra: int = 0) -> str:
    """`examples/NN.txt`, or `NN-P.txt` for an extra example. They are committed, so a missing one is a bug."""
    name = f"{day:02}-{extra}" if extra else f"{day:02}"
    text = _read(f"examples/{name}.txt")
    if text is None:
        raise FileNotFoundError(f"no example {name}.txt")
    return text


def accepted_answer(day: int, part: int) -> str | None:
    """From `answers.txt` (`NN P answer`), or None when there is none."""
    for line in (_read("answers.txt") or "").split("\n"):
        if line.startswith(f"{day:02} {part} "):
            return line.split(" ", 2)[2].rstrip("\r") or None
    return None
