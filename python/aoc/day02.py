"""Day 2: Fulminating Farmland. How far a program of colours takes a robot along waypoints that repeat six colours.

Part one follows the program as written, part two always takes the remaining instruction that goes furthest.
"""

from collections import Counter
from itertools import pairwise

from aoc.puzzle import Day, Part
from aoc.text import require_only

COLOURS = "roygbv"  # the robot starts at a red waypoint, number 0
LAP = len(COLOURS)

SKIPPED = dict.fromkeys(map(ord, " \t\n\f\r"))
"""Not `words`, which skips every character up to the space: on this day all the ports skip just these five."""


def part_one_naive(text: str) -> int:
    """Goes from waypoint to waypoint. The number of the last one is the distance."""
    waypoint = 0
    for colour in _parse(text):
        waypoint += 1
        while COLOURS[waypoint % LAP] != colour:
            waypoint += 1
    return waypoint


def part_two_naive(text: str) -> int:
    """Before each move looks for the furthest waypoint whose colour is still among the instructions."""
    program = _parse(text)
    left = Counter(program)
    waypoint = 0
    for _ in program:
        waypoint += LAP
        while not left[COLOURS[waypoint % LAP]]:
            waypoint -= 1
        left[COLOURS[waypoint % LAP]] -= 1
    return waypoint


def part_one(text: str) -> int:
    colours = [COLOURS.index(colour) for colour in "r" + _parse(text)]
    # The next waypoint is 1 away, and its colour is one further; `%` is never negative here.
    return sum((target - colour - 1) % LAP + 1 for colour, target in pairwise(colours))


def part_two(text: str) -> int:
    """The robot's own colour is a whole lap away, the colour just behind it one less, and so on. So the robot uses
    up red, then steps back through violet, blue, ..., orange, using up each colour that is there. Every move is
    a lap, less the steps back, which add up to the way from red to the last of these colours."""
    program = _parse(text)
    steps_back = max((-number % LAP for number, colour in enumerate(COLOURS) if colour in program), default=0)
    return LAP * len(program) - steps_back


def _parse(text: str) -> str:
    program = text.translate(SKIPPED)
    require_only(program, COLOURS)
    return program


DAY = Day(2, Part(part_one, naive=part_one_naive), Part(part_two, naive=part_two_naive, example=2))
