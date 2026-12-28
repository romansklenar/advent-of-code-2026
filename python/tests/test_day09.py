import random

from aoc import data
from aoc.day09 import DAY, part_two
from aoc.errors import Malformed, NoAnswer, Unsupported
from tests import support

PRINT_TIMES = {"|": 2, "-": 3, "F": 5, "7": 7, "L": 11, "J": 13}


def random_circuit(rng: random.Random, height: int, width: int, blocks: int) -> list[str]:
    """The outline of a random tree of at most this many blocks of 2 x 2 tiles, on a board of height x width blocks.
    What it does not reach is an obstruction."""
    start = (rng.randrange(height), rng.randrange(width))
    # Each tile starts in the small circuit of its block; two blocks are joined by turning two pairs of ends.
    ends = {start: set[tuple[int, int]]()}
    while len(ends) < min(blocks, height * width):
        row, column = rng.choice(list(ends))
        down, right = rng.choice([(0, 1), (1, 0), (0, -1), (-1, 0)])
        neighbour = (row + down, column + right)
        if neighbour not in ends and 0 <= neighbour[0] < height and 0 <= neighbour[1] < width:
            ends[row, column].add((down, right))
            ends[neighbour] = {(-down, -right)}
    shapes = {
        frozenset({(1, 0), (0, 1)}): "F",
        frozenset({(1, 0), (0, -1)}): "7",
        frozenset({(-1, 0), (0, 1)}): "L",
        frozenset({(-1, 0), (0, -1)}): "J",
        frozenset({(-1, 0), (1, 0)}): "|",
        frozenset({(0, -1), (0, 1)}): "-",
    }
    board = [["#"] * (2 * width) for _ in range(2 * height)]
    for (row, column), openings in ends.items():
        for below in (0, 1):
            for beside in (0, 1):
                # Out of the block, where it is open; otherwise along the inside of its edge.
                vertical, horizontal = (2 * below - 1, 0), (0, 2 * beside - 1)
                along_row, along_column = (0, 1 - 2 * beside), (1 - 2 * below, 0)
                shape = frozenset(
                    (
                        vertical if vertical in openings else along_row,
                        horizontal if horizontal in openings else along_column,
                    )
                )
                board[2 * row + below][2 * column + beside] = shapes[shape]
    return ["".join(row) for row in board]


def damage(rng: random.Random, rows: list[str], share: float) -> str:
    return "\n".join("".join("." if tile != "#" and rng.random() < share else tile for tile in row) for row in rows)


def print_time(rows: list[str]) -> int:
    return sum(
        PRINT_TIMES.get(tile, 0) * (1 + y + 1000 * x) for y, row in enumerate(rows) for x, tile in enumerate(row)
    )


def needs_guesses(text: str) -> bool:
    try:
        part_two(text, search_steps=0)
    except Unsupported:
        return True
    except NoAnswer:
        pass
    return False


class Day09Test(support.DayTest):
    day = DAY

    def test_examples(self) -> None:
        self.expect(1, data.example(9), 290521)
        self.expect(2, data.example(9), 662985)
        self.expect(support.BOTH, data.example(9, 2), 50104)
        self.expect(1, data.example(9, 3), 1853455)
        self.expect(2, data.example(9, 3), 2663193, naive_may_refuse=True)

    def test_line_ends(self) -> None:
        self.expect(support.BOTH, "\r\n\nF-7\r\n|#|\r\nL-J\r\n\r\n", 50104)

    def test_no_traces(self) -> None:
        for text in ("", "\n\r\n", "##\n##"):
            self.expect(1, text, 0)
            self.expect_error(2, text, NoAnswer)

    def test_undamaged_boards(self) -> None:
        self.expect(support.BOTH, "F7\nLJ", print_time(["F7", "LJ"]))
        # Two circuits are fine as long as they need not be one.
        self.expect(1, "F7F7\nLJLJ", print_time(["F7F7", "LJLJ"]))
        self.expect_error(2, "F7F7\nLJLJ", NoAnswer)

    def test_open_boards(self) -> None:
        self.expect(support.BOTH, "..\n..", print_time(["F7", "LJ"]))
        # Only the corners follow. A 4 x 4 board has several circuits, and a 5 x 5 one has none.
        self.expect(1, "....\n" * 4, print_time(["F##7", "####", "####", "L##J"]))
        self.expect_error(2, "....\n" * 4, NoAnswer)
        self.expect_error(2, ".....\n" * 5, NoAnswer)

    def test_contradictions(self) -> None:
        # Over the edge, into an obstruction, two neighbours that disagree, a dead end, a trace on its own.
        for text in ("-7\nLJ", "F-#\n|#.\nL-J", "F77\nLJ|\n#LJ", "...", "."):
            self.expect_error(support.BOTH, text, NoAnswer)
        # All four neighbours connect to the damaged trace in the middle.
        self.expect_error(support.BOTH, "F7#\nL.7\n#LJ", NoAnswer)

    def test_malformed_boards(self) -> None:
        for text in ("F7\nL", "F7\n\nLJ", " F7\n LJ", "F7 \nLJ ", "F7\nLS", "F7\rLJ", "f7\nlj", "\ufeffF7\nLJ"):
            self.expect_error(support.BOTH, text, Malformed)
        # Also where the traces contradict each other.
        self.expect_error(support.BOTH, "--\n-x", Malformed)

    def test_random_circuits(self) -> None:
        """Damaged boards that have at least the circuit they were drawn from."""
        rng = random.Random(2026)
        outcomes = set()
        for _ in range(300):
            circuit = random_circuit(rng, 3, 3, rng.randint(1, 9))
            text = damage(rng, circuit, rng.uniform(0.4, 0.9))
            self.expect_agreement(support.BOTH, text)
            outcome = self.outcome(2, text)
            self.assertIn(outcome if isinstance(outcome, str) else type(outcome), (str(print_time(circuit)), NoAnswer))
            outcomes.add((type(outcome), needs_guesses(text)))
        self.assertLessEqual({(str, False), (NoAnswer, True)}, outcomes)

    def test_guesses_find_the_only_circuit(self) -> None:
        rng = random.Random(9)
        guessed = 0
        for _ in range(1000):
            circuit = random_circuit(rng, 4, 4, 16)
            text = damage(rng, circuit, rng.uniform(0.5, 0.8))
            outcomes = DAY.parts[1].outcomes(text)
            self.assertEqual(len({str(outcome) for outcome in outcomes.values()}), 1)
            if outcomes["reference"] == str(print_time(circuit)):
                guessed += needs_guesses(text)
            else:
                self.assertIsInstance(outcomes["reference"], NoAnswer)
        self.assertGreater(guessed, 3)

    def test_random_tiles(self) -> None:
        rng = random.Random(12)
        outcomes = set()
        for _ in range(1500):
            width = rng.randint(1, 5)
            tiles = rng.choices("#.|-F7LJ", weights=(6, 60, 1, 1, 1, 1, 1, 1), k=width * rng.randint(1, 5))
            text = "\n".join("".join(tiles[start : start + width]) for start in range(0, len(tiles), width))
            self.expect_agreement(support.BOTH, text)
            outcomes |= {type(self.outcome(part, text)) for part in support.BOTH}
        self.assertEqual(outcomes, {str, NoAnswer})

    def test_long_strip(self) -> None:
        # The loop rule decides it from the ends, a few traces at a time.
        length = 1000
        circuit = ["F" + "-" * (length - 2) + "7", "L" + "-" * (length - 2) + "J"]
        self.expect(2, "\n".join(["." * length] * 2), print_time(circuit), naive_may_refuse=True)

    def test_long_chain(self) -> None:
        # The lower row follows from the left to the right, one trace after another.
        self.expect(1, "F7" * 1000 + "\n" + ".." * 1000, print_time(["F7" * 1000, "LJ" * 1000]))
        self.expect_error(2, "F7" * 1000 + "\n" + ".." * 1000, NoAnswer, naive_may_refuse=True)

    def test_deep_search(self) -> None:
        # Thousands of guesses one after another, far more than Python's limit of nested calls.
        self.expect_error(2, ("." * 80 + "\n") * 80, NoAnswer, naive_may_refuse=True)

    def test_chessboard_colours(self) -> None:
        # Hopeless to search, but the board has one more trace of one colour.
        self.expect_error(2, ("." * 41 + "\n") * 41, NoAnswer, naive_may_refuse=True)

    def test_search_that_takes_too_long(self) -> None:
        # Two rooms, each with one more trace of one colour, but not the same colour: only a search could tell that
        # there is no circuit. The wall between them must not make the steps slower.
        for wall in (2, 10_000):
            rooms = ("." * 7 + "#" * wall + "." * 7 + "\n") * 7
            with self.assertRaises(Unsupported):
                part_two(rooms, search_steps=20_000)

    def test_the_limit_counts_steps_not_guesses(self) -> None:
        # Two circuits, found after a few guesses that decide many sides at once.
        board = "....\n" * 4
        with self.assertRaises(NoAnswer):
            part_two(board, search_steps=16)
        with self.assertRaises(Unsupported):
            part_two(board, search_steps=15)
