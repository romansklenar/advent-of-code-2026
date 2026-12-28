"""Day 8: Word Pass. The letters at some positions of a string that grows out of a short seed.

Step n appends the n letters that begin at the n-th one, in reverse order. Positions count from 1.
"""

from math import isqrt

from aoc.errors import Malformed, NoAnswer, Unsupported
from aoc.puzzle import Day, Part
from aoc.text import lines_of_words, to_number

SHIFT = 10**14
"""What part two adds to the start of the password."""

LONGEST_PASSWORD = 2**20

NAIVE_LENGTH = 2**25
"""The naive versions build no longer string. Part two needs about 2.8 * 10**7 letters."""


def part_one_naive(text: str) -> str:
    seed, positions = _parse(text)
    if positions and positions[-1] > NAIVE_LENGTH:
        raise Unsupported("the string would be too long to build")
    return _read(seed, list(positions))


def part_two_naive(text: str) -> str:
    """Goes one copy back, to positions that a string can reach, and reads the letters there."""
    seed, positions = _parse(text, SHIFT)
    # Step n copies letters before position 2n.
    if positions and positions[-1] > _length_after(NAIVE_LENGTH // 2, len(seed)):
        raise Unsupported("the string would be too long to build")
    return _read(seed, [_source_by_root(position - len(seed)) for position in positions])


def _read(seed: str, positions: list[int]) -> str:
    """Builds the string, literally as the puzzle tells it, up to the last of the positions."""
    size = max(positions, default=0)
    # Not a str: `+=` may copy it whole at every step.
    grown = bytearray(seed, "ascii")
    step = 0
    while len(grown) < size:
        step += 1
        grown += grown[step - 1 : 2 * step - 1][::-1]
    return "".join(chr(grown[position - 1]) for position in positions)


def _source_by_root(appended: int) -> int:
    """The position that the `appended`-th letter after the seed was copied from. The first n steps append
    n(n + 1)/2 letters, and a square root solves that for n."""
    step = (isqrt(8 * appended - 7) + 1) // 2
    return 2 * step - (appended - step * (step - 1) // 2)


def part_one(text: str) -> str:
    seed, positions = _parse(text)
    return "".join(letter_at(position, seed) for position in positions)


def part_two(text: str) -> str:
    seed, positions = _parse(text, SHIFT)
    return "".join(letter_at(position, seed) for position in positions)


def letter_at(position: int, seed: str) -> str:
    """Follows the copies back into the seed, without building the string."""
    while position > len(seed):
        step = _step_that_wrote(position, len(seed))
        nth = position - _length_after(step - 1, len(seed))
        position = 2 * step - nth
    return seed[position - 1]


def _step_that_wrote(position: int, seed_length: int) -> int:
    """The first step after which the string reaches the position, by binary search. Not `bisect` over a
    `range`: it takes no numbers beyond 64 bits."""
    low, high = 1, 2 ** (position.bit_length() // 2 + 1)
    while low < high:
        middle = (low + high) // 2
        if _length_after(middle, seed_length) < position:
            low = middle + 1
        else:
            high = middle
    return low


def _length_after(step: int, seed_length: int) -> int:
    return seed_length + step * (step + 1) // 2


def _parse(text: str, shift: int = 0) -> tuple[str, range]:
    """The seed and the positions of the password."""
    # Sorted, as the lines may come in any order.
    match sorted(lines_of_words(text)):
        case [["Password", "length:", length_word], ["Password", "start:", start_word], ["Seed:", seed]]:
            start, length = to_number(start_word), to_number(length_word)
        case _:
            raise Malformed("expected one line each for the seed, the password start and the password length")
    if not (seed.isascii() and seed.isalpha()):
        raise Malformed(f"not a seed of letters: {seed[:30]!r}")
    if start < 1 or length < 0:
        raise Malformed("the password starts before the first letter or has a negative length")
    if length > LONGEST_PASSWORD:
        raise Unsupported(f"a password of more than {LONGEST_PASSWORD} letters")
    positions = range(start + shift, start + shift + length)
    # Step 2 would copy the third letter, which a seed of one letter never gets.
    if len(seed) == 1 and positions and positions[-1] > 2:
        raise NoAnswer("a seed of one letter grows to two letters only")
    return seed, positions


DAY = Day(8, Part(part_one, naive=part_one_naive), Part(part_two, naive=part_two_naive))
