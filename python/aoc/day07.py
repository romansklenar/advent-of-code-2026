"""Day 7: Lava Flows. Where SHOVEL (part one) and X (part two) are, by instructions that refer to each other.

Names repeat in the input, and X is only ever a neighbour. So a line does not define a location: it is an equation,
and all of them are solved together.
"""

from collections.abc import Iterable, Iterator
from fractions import Fraction

from aoc.errors import Malformed, NoAnswer, Unsupported
from aoc.puzzle import Day, Part
from aoc.text import lines_of_words, to_number

type Terms = dict[str, int | Fraction]
"""A sum of locations, each times its factor (never 0), and of a fixed point, whose coordinates are the factors of
AXES. So `10,20 + 2 A - B` is `{"x": 10, "y": 20, "A": 2, "B": -1}`."""

type Row = dict[str, Fraction]

AXES = ("x", "y")  # in lower case, so no location has such a name
ZERO = Fraction()
MOST_TERMS = 100
"""The reference gives up when a solution mentions more locations: such systems take cubic time, and their numbers
grow."""
NAIVE_LINES = 2000


def part_one_naive(text: str) -> str:
    return _locate_naive(text, "SHOVEL")


def part_two_naive(text: str) -> str:
    return _locate_naive(text, "X")


def _locate_naive(text: str, wanted: str) -> str:
    """Textbook Gauss-Jordan elimination: a newly solved location disappears from all the earlier rows at once."""
    if text.count("\n") >= NAIVE_LINES:
        raise Unsupported(f"more than {NAIVE_LINES} lines")
    rows: dict[str, Row] = {}  # each equals zero and has the factor 1 at the location it is solved for
    for equation in _parse(text):
        row = {name: Fraction(factor) for name, factor in equation.items()}
        for name in equation:
            if name in rows:
                row = _eliminate(name, row, rows[name])
        unsolved = [name for name in row if name not in AXES]
        if unsolved:
            new = unsolved[0]
            new_row = {name: factor / row[new] for name, factor in row.items()}
            rows = {name: _eliminate(new, old_row, new_row) for name, old_row in rows.items()}
            rows[new] = new_row
        elif row:
            raise Malformed("the instructions contradict each other")
    if wanted not in rows or rows[wanted].keys() - {wanted, *AXES}:
        raise NoAnswer(f"{wanted} is not determined")
    # The row reads "location - point = 0".
    return _whole_point({name: -factor for name, factor in rows[wanted].items()})


def _eliminate(name: str, row: Row, solved: Row) -> Row:
    """The row without this location, by subtracting a multiple of the row solved for it."""
    if name not in row:
        return row
    multiple = {other: row[name] * factor for other, factor in solved.items()}
    difference = {other: row.get(other, ZERO) - multiple.get(other, ZERO) for other in row | multiple}
    return {other: factor for other, factor in difference.items() if factor}


def part_one(text: str) -> str:
    return _locate(text, "SHOVEL")


def part_two(text: str) -> str:
    return _locate(text, "X")


def _locate(text: str, wanted: str) -> str:
    solutions: dict[str, Terms] = {}
    for equation in _parse(text):
        _replace_solved(equation, solutions)
        unsolved = [name for name in equation if name not in AXES]
        if unsolved:
            # Dividing by 1 or -1 keeps integers integers, and those are much faster than fractions.
            name = next((name for name in unsolved if abs(equation[name]) == 1), unsolved[0])
            solutions[name] = _solve_for(name, equation)
            if len(equation) > MOST_TERMS:
                raise Unsupported(f"a location depends on more than {MOST_TERMS} others")
        elif equation:
            raise Malformed("the instructions contradict each other")
    location: Terms = {wanted: 1}
    _replace_solved(location, solutions)
    if location.keys() - AXES:
        raise NoAnswer(f"{wanted} is not determined")
    return _whole_point(location)


def _replace_solved(terms: Terms, solutions: dict[str, Terms]) -> None:
    """Replaces, in place, every solved location by its solution.

    A solution can mention locations that were solved after it. Only now, when it is needed, is it brought up to date,
    also in place, so the next reader finds it done. The stack replaces a recursion as deep as the longest chain. It
    comes to an end because a solution mentions only locations solved later than its own.
    """
    stack = [terms]
    while stack:
        current = stack[-1]
        solved = [name for name in current if name in solutions]
        stale = [solutions[name] for name in solved if not solutions.keys().isdisjoint(solutions[name])]
        if stale:
            stack += stale
            continue
        for name in solved:
            factor = current.pop(name)
            _add(current, ((other, factor * value) for other, value in solutions[name].items()))
        stack.pop()


def _solve_for(name: str, equation: Terms) -> Terms:
    factor = equation[name]
    inverse = factor if abs(factor) == 1 else Fraction(1, factor)
    return {other: -value * inverse for other, value in equation.items() if other != name}


def _add(terms: Terms, more: Iterable[tuple[str, int | Fraction]]) -> None:
    for name, factor in more:
        if total := terms.get(name, 0) + factor:
            terms[name] = total
        else:
            terms.pop(name, None)


def _whole_point(point: Terms) -> str:
    x, y = (point.get(axis, 0) for axis in AXES)
    if x.denominator != 1 or y.denominator != 1:
        raise NoAnswer("the location is not at whole coordinates")
    return f"{x},{y}"


def _parse(text: str) -> Iterator[Terms]:
    """Every line as a sum that equals zero."""
    for line in lines_of_words(text):
        equation: Terms = {}
        match line:
            case [place, "is", "at", point]:
                _add(equation, [*_point(point), (_name(place), -1)])
            case [place, "is", offset, "from", start]:
                _add(equation, [*_point(offset), (_name(start), 1), (_name(place), -1)])
            case [place, "is", "between", one, "and", other]:
                _add(equation, [(_name(one), 1), (_name(other), 1), (_name(place), -2)])
            case _:
                raise Malformed(f"not an instruction: {' '.join(line)[:60]!r}")
        yield equation


def _name(word: str) -> str:
    if word.isascii() and word.isalpha() and word.isupper():
        return word
    raise Malformed(f"not a name in capital letters: {word[:30]!r}")


def _point(word: str) -> Iterator[tuple[str, int]]:
    coordinates = word.split(",")
    if len(coordinates) != 2:
        raise Malformed(f"not a pair of coordinates: {word[:30]!r}")
    return zip(AXES, map(to_number, coordinates), strict=True)


DAY = Day(7, Part(part_one, naive=part_one_naive), Part(part_two, naive=part_two_naive, example=2))
