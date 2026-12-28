import random
from collections import Counter

from aoc import data
from aoc.day12 import DAY, part_one, part_one_naive
from aoc.day12_best import part_one_best
from aoc.errors import AocError, Malformed, NoAnswer, Unsupported
from aoc.puzzle import Outcome, Version, describe, same
from tests import support

CLOSED = ("xxx xxx xxx", "### ### ###")
CORRIDOR = ("xxx TTT xxx", "### ... ###")


def schematic(**rooms: tuple[str, str]) -> str:
    """Rooms by name; a space ends a row of a diagram."""
    return "\n".join(
        f'Room "{name}":\n\n' + "\n\n".join(diagram.replace(" ", "\n") for diagram in diagrams) + "\n"
        for name, diagrams in rooms.items()
    )


def random_schematic(rng: random.Random, size: int) -> str:
    """Mostly open rooms, so that there are many loops, or winding ones, so that a way through few of them can be longer
    than one through many. On the border only the middle of a side is open or has a room
    other than the closed one, with a few exceptions."""
    names = "Tabc"[: rng.randint(1, 4)]
    exceptions = rng.choice((0, 0, 0.02))
    floor = rng.choice((2, 12))

    def diagram(inside: str, border: str) -> str:
        def cell(row: int, column: int) -> str:
            on_border = row in (0, size - 1) or column in (0, size - 1)
            if on_border and size // 2 not in (row, column) and rng.random() >= exceptions:
                return border
            return rng.choice(inside)

        return " ".join("".join(cell(row, column) for column in range(size)) for row in range(size))

    rooms = {
        name: (diagram(names * 12 + "x", "x"), diagram("." * rng.choice((floor, 12)) + "#", "#")) for name in names
    }
    closed = " ".join(["x" * size] * size), " ".join(["#" * size] * size)
    return schematic(**rooms, x=closed)


class Day12Test(support.DayTest):
    day = DAY

    def expect_at(self, expansions: int, text: str, wanted: Outcome | None = None) -> Outcome:
        """Both fast versions have this outcome after so many expansions, and so does the naive one, except that it
        also walks what the others refuse. Returns the outcome."""
        outcome = Version("reference", lambda text: part_one(text, expansions)).outcome(text)
        best = Version("best", lambda text: part_one_best(text, expansions)).outcome(text)
        naive = Version("naive", lambda text: part_one_naive(text, expansions)).outcome(text)
        self.assertIsInstance(naive, (str, AocError))
        for name, other in (("best", best), ("naive", naive), ("wanted", outcome if wanted is None else wanted)):
            if not same(outcome, other) and not (name == "naive" and isinstance(outcome, Unsupported)):
                self.fail(
                    f"{expansions} expansions of {text!r}: reference {describe(outcome)!r}, {name} {describe(other)!r}"
                )
        return outcome

    def test_example(self) -> None:
        self.expect(1, data.example(12), 19472200, naive_may_refuse=True)

    def test_example_with_few_expansions(self) -> None:
        self.expect_at(0, data.example(12), "40")
        self.expect_at(1, data.example(12))
        self.expect_at(2, data.example(12))

    def test_real_input_without_expansions(self) -> None:
        text = data.real_input(12)
        if text is None:
            self.skipTest("no real input here")
        outcome = Version("reference", lambda text: part_one(text, 0)).outcome(text)
        for solve in (part_one_naive, part_one_best):
            # assertEqual would show the numbers.
            self.assertTrue(str(solve(text, 0)) == outcome, "the versions differ")

    def test_the_naive_version_refuses_a_large_map(self) -> None:
        with self.assertRaises(Unsupported):
            part_one_naive(data.example(12))
        with self.assertRaises(Unsupported):
            part_one_naive(data.example(12), 100_000)

    def test_one_cell(self) -> None:
        self.expect(1, schematic(T=("T", ".")), 0)
        self.expect_error(1, schematic(T=("T", "#")), NoAnswer)

    def test_straight_corridor(self) -> None:
        text = schematic(T=CORRIDOR, x=CLOSED)
        for expansions in range(3):
            self.expect_at(expansions, text, str(3 ** (expansions + 2) - 1))
        self.expect(1, text, 3**10 - 1, naive_may_refuse=True)

    def test_steps_beyond_64_bits(self) -> None:
        text = schematic(T=CORRIDOR, x=CLOSED)
        for solve in (part_one, part_one_best):
            self.assertEqual(solve(text, 60), 3**62 - 1)

    def test_no_way_across(self) -> None:
        for recursive, mundane in (("TxT", "..."), ("TTT", ".#."), ("TTT", "#..")):
            text = schematic(T=(f"xxx {recursive} xxx", f"### {mundane} ###"), x=CLOSED)
            self.expect_at(0, text, NoAnswer())
            self.expect_error(1, text, NoAnswer, naive_may_refuse=True)

    def test_openings_away_from_the_middle(self) -> None:
        # A corner has an opening on two sides, and two openings side by side are connected.
        for mundane in (".## ... ###", "### ... #..", "... ... ..."):
            text = schematic(T=("xxx TTT xxx", mundane), x=CLOSED)
            self.assertIsInstance(self.expect_at(0, text), Unsupported)
            self.expect_error(1, text, Unsupported, naive_may_refuse=True)
        # The mundane diagram is fine here, but the recursive one has a way through its top row.
        self.assertIsInstance(self.expect_at(0, schematic(T=("TTT TTT xxx", "### ... ###"), x=CLOSED)), Unsupported)

    def test_harmless_openings_away_from_the_middle(self) -> None:
        closed = "##### ##### ##### ##### #####"
        nothing = "xxxxx xxxxx xxxxx xxxxx xxxxx"
        dead_end = schematic(T=("xxxxx xxxxx TTTTT xxxxx xxxxx", "#.### ##### ..... ##### #####"), x=(nothing, closed))
        self.expect_at(0, dead_end, "24")
        self.expect_at(1, dead_end, "124")
        # A round walk that comes back to the opening it started from is a dead end too.
        cross = "##.## ##.## ..... ##.## ##.##"
        bend = "##### ##### ...## ##.## ##.##"
        round_walk = schematic(
            T=("xcbxx xccxx TTTTT xxxxx xxxxx", "##### ##### ..... ##### #####"),
            c=(nothing, cross),
            b=(nothing, bend),
            x=(nothing, closed),
        )
        self.expect_at(0, round_walk, "24")
        # A room that is not in the workshop does not matter.
        self.expect_at(1, schematic(T=CORRIDOR, x=CLOSED, u=("uuu uuu uuu", "... ... ...")), "26")

    def test_layout(self) -> None:
        text = schematic(T=CORRIDOR, x=CLOSED)
        for variant in (text.replace("\n", "\r\n"), text.replace("\n\n", "\n"), " \n" + text.replace("\n", " \n\t")):
            self.expect(1, variant, 3**10 - 1, naive_may_refuse=True)

    def test_empty_input(self) -> None:
        for text in ("", " \r\n\n"):
            self.expect_error(1, text, NoAnswer)

    def test_malformed_input(self) -> None:
        good = schematic(T=CORRIDOR, x=CLOSED)
        for text in (
            schematic(x=CLOSED),  # no room T
            good + good,  # rooms twice
            "xxx\n" + good,  # a row before the first room
            good + 'Room "y":\n',  # no diagrams
            good + "xxx\n",  # a row too many
            good.replace('"T":', '"T"'),
            good.replace('"T":', '"TT":'),
            good.replace("Room", "room"),
            good.replace("TTT", "TyT"),  # an unknown room
            good.replace("TTT", "T T"),
            good.replace("TTT", "TT"),
            good.replace("...", ".o."),
            schematic(T=("TT TT", ".. ..")),  # no middle
            schematic(T=CORRIDOR, x=("x", "#")),  # another size
            schematic(T=("TTT TTT TTT", ".")),
        ):
            self.expect_error(1, text, Malformed)

    def test_random_schematics(self) -> None:
        rng = random.Random(2026)
        outcomes = Counter[type[Outcome]]()
        for _ in range(500):
            size = rng.choice((3, 5, 7))
            text = random_schematic(rng, size)
            for expansions in range(3 if size == 3 else 2):
                outcomes[type(self.expect_at(expansions, text))] += 1
        self.assertEqual(set(outcomes), {str, NoAnswer, Unsupported})
        self.assertGreater(min(outcomes.values()), 100)
