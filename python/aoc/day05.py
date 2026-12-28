"""Day 5: Rhythmic Factory. The sum of the numbers that a row of buttons can put on a display that starts at 0.

Part one allows three presses and has no limit on the number, part two any number of presses on four digits.
"""

from collections.abc import Callable
from itertools import product

from aoc.errors import Malformed, Unsupported
from aoc.puzzle import Day, Part
from aoc.text import require_only, to_number, words

type Button = Callable[[int], int]
"""What the display shows after a press."""

LARGEST_SHOWN = 9999
LONGEST_REPLACEMENT = 10_000
"""Digits. Three presses can multiply the lengths of three operands, which would fill the memory."""

MOST_NUMBERS = 1_000_000
"""Part one gives up beyond so many after a press: they grow with the cube of the number of buttons."""

NAIVE_BUTTONS = 50
NAIVE_LABEL = 20
"""Characters. Even the longest replacement by such labels stays below LONGEST_REPLACEMENT."""


def part_one_naive(text: str) -> int:
    """Tries every sequence of three presses, with the display as text."""
    labels = _labels_naive(text)
    numbers = {0}
    for sequence in product(labels, repeat=3):
        shown = "0"
        for label in sequence:
            shown = _press_naive(label, shown)
            numbers.add(int(shown))
    return sum(numbers)


def part_two_naive(text: str) -> int:
    labels = _labels_naive(text)
    numbers = {"0"}
    waiting = ["0"]
    while waiting:
        shown = waiting.pop()
        for label in labels:
            after = _press_naive(label, shown)
            if len(after) <= 4 and after not in numbers:
                numbers.add(after)
                waiting.append(after)
    return sum(map(int, numbers))


def _labels_naive(text: str) -> list[str]:
    _parse(text)  # only to refuse the same inputs
    labels = [word[1:-1] for word in words(text)]
    if len(labels) > NAIVE_BUTTONS or any(len(label) > NAIVE_LABEL for label in labels):
        raise Unsupported("too many or too long buttons for the naive version")
    return labels


def _press_naive(label: str, shown: str) -> str:
    if label == "oct":
        return f"{int(shown):o}"
    if label == "bksp":
        return shown[:-1] or "0"
    if label.startswith("*"):
        return str(int(shown) * int(label[1:]))
    if label.startswith("/"):
        return str(int(shown) // int(label[1:]))
    if "->" in label:
        old, new = label.split("->")
        return str(int(shown.replace(old, new)))
    return str(int(shown + label))


def part_one(text: str, limit: int = MOST_NUMBERS) -> int:
    buttons = _parse(text)
    numbers = {0}
    new = {0}
    for _ in range(3):
        after: set[int] = set()
        for shown in new:
            after.update([press(shown) for press in buttons])
            if len(after) > limit:
                raise Unsupported(f"more than {limit} numbers after a press")
        new = after - numbers
        numbers |= new
    return sum(numbers)


def part_two(text: str) -> int:
    buttons = _parse(text)
    seen = [False] * (LARGEST_SHOWN + 1)
    seen[0] = True
    numbers = [0]
    for shown in numbers:  # grows while we go through it
        for press in buttons:
            after = press(shown)
            if after <= LARGEST_SHOWN and not seen[after]:
                seen[after] = True
                numbers.append(after)
    return sum(numbers)


def _replace(shown: str, old: str, new: str) -> int:
    growth = shown.count(old) * (len(new) - len(old))
    if growth > 0 and len(shown) + growth > LONGEST_REPLACEMENT:
        raise Unsupported(f"a replacement lengthens the number to more than {LONGEST_REPLACEMENT} digits")
    return int(shown.replace(old, new))


def _parse(text: str) -> list[Button]:
    return [_button(word) for word in words(text)]


def _button(word: str) -> Button:
    if not (word.startswith("[") and word.endswith("]")):
        raise Malformed(f"not a button: {word[:30]!r}")
    label = word[1:-1]
    if label == "oct":
        return lambda shown: int(f"{shown:o}")
    if label == "bksp":
        return lambda shown: shown // 10
    if label.startswith("*"):
        factor = _operand(label[1:])
        return lambda shown: shown * factor
    if label.startswith("/"):
        divisor = _operand(label[1:])
        if divisor == 0:
            raise Malformed("a division by zero")
        return lambda shown: shown // divisor
    old, arrow, new = label.partition("->")
    if arrow:
        _operand(old)
        _operand(new)
        return lambda shown: _replace(str(shown), old, new)
    # Leading zeros count, and a displayed 0 needs no special case.
    number, shift = _operand(label), 10 ** len(label)
    return lambda shown: shown * shift + number


def _operand(digits: str) -> int:
    """`to_number` alone would accept a sign."""
    require_only(digits, "0123456789")
    return to_number(digits)


DAY = Day(5, Part(part_one, naive=part_one_naive), Part(part_two, naive=part_two_naive))
