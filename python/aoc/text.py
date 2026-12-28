"""Reading the input. `str.split()`, `str.splitlines()` and `int()` accept more than a puzzle means: the blanks
and digits of every script, a lone carriage return as the end of a line, `1_000`."""

from aoc.errors import Malformed

_BLANKS = dict.fromkeys(range(ord(" ") + 1), " ")


def words(text: str) -> list[str]:
    """The words of the text. Every character up to the space separates them (so also the `\\r` of a `\\r\\n`),
    and no other blank does."""
    return [word for word in text.translate(_BLANKS).split(" ") if word]


def lines_of_words(text: str) -> list[list[str]]:
    """The words of every line that is not blank. Only `\\n` ends a line."""
    return [line_words for line in text.split("\n") if (line_words := words(line))]


def to_number(word: str) -> int:
    """The integer of any length, with an optional sign (`+7` too)."""
    if word.isascii() and (word.isdecimal() or (word[:1] in ("+", "-") and word[1:].isdecimal())):
        return int(word)
    raise Malformed(f"not an integer: {word[:30]!r}")


def require_only(text: str, allowed: str) -> None:
    """Refuses the text when it has a character other than those of `allowed`."""
    if unknown := set(text) - set(allowed):
        raise Malformed(f"unknown character {min(unknown)!r}")
