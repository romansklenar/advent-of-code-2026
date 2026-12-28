package aoc.day09

import aoc.Data
import aoc.ErrorKind
import aoc.Outcome
import aoc.Version
import aoc.expect
import aoc.expectAcceptedAnswers
import aoc.expectAgreement
import aoc.expectError
import kotlin.random.Random
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class Day09Test {
    private val partOne = day09.parts[0]
    private val partTwo = day09.parts[1]

    @Test
    fun examples() {
        partOne.expect(Data.example(9), 290521)
        partOne.expect(Data.example(9, 2), 50104)
        partOne.expect(Data.example(9, 3), 1853455)
        partTwo.expect(Data.example(9), 662985)
        partTwo.expect(Data.example(9, 2), 50104)
        partTwo.expect(Data.example(9, 3), 2663193, naiveMayRefuse = true)
    }

    @Test
    fun emptyLinesAroundTheBoardAndCarriageReturnsAreIgnored() =
        day09.expect("\r\n\n" + Data.example(9, 2).replace("\n", "\r\n") + "\r\n\n", 50104)

    @Test
    fun boardsWithoutTraces() {
        for (input in listOf("", "\n\r\n", "#", "##\n##")) {
            partOne.expect(input, 0)
            partTwo.expectError(input, ErrorKind.NO_ANSWER)
        }
    }

    @Test
    fun emptyBoards() {
        day09.expect("..\n..", 5 * 1 + 7 * 1001 + 11 * 2 + 13 * 1002)
        // Only the corners follow from their neighbours, and there is more than one circuit.
        partOne.expect(emptyBoard(4), 5 * 1 + 7 * 3001 + 11 * 4 + 13 * 3004)
        partTwo.expectError(emptyBoard(4), ErrorKind.NO_ANSWER)
    }

    /** More black tiles than white ones: without that check the larger board takes too many guesses. */
    @Test
    fun unbalancedBoardsHaveNoCircuit() {
        partTwo.expectError(emptyBoard(3), ErrorKind.NO_ANSWER)
        partTwo.expectError(emptyBoard(9), ErrorKind.NO_ANSWER, naiveMayRefuse = true)
    }

    @Test
    fun theExamplesNeedNoGuesses() {
        for (extra in listOf(0, 2, 3)) assertFalse(needsGuesses(Data.example(9, extra)))
    }

    @Test
    fun twoSeparateCircuitsAreNotOne() {
        val left = 5 * 1 + 7 * 1001 + 11 * 2 + 13 * 1002
        val right = 5 * 3001 + 7 * 4001 + 11 * 3002 + 13 * 4002
        for (board in listOf("F7#F7\nLJ#LJ", "..#..\n..#..")) {
            partOne.expect(board, left + right)
            partTwo.expectError(board, ErrorKind.NO_ANSWER)
        }
        // Without an obstruction between them.
        partTwo.expectError("F7F7\nLJLJ", ErrorKind.NO_ANSWER)
    }

    @Test
    fun contradictionsHaveNoAnswer() {
        val offTheBoard = listOf("-", "|", "J.\n..", ".L\n..", "F7\nL-")
        val intoAnObstruction = listOf("F#\n..", "F-7\nL#J")
        val neighboursThatDoNotFit = listOf("F7.\n.LJ\n...", "F|7\nL-J", "F-7\n|FJ\nL-J")
        val fewerThanTwoWaysOut = listOf(".", "..", "...\n.##")
        for (board in offTheBoard + intoAnObstruction + neighboursThatDoNotFit + fewerThanTwoWaysOut) {
            day09.expectError(board, ErrorKind.NO_ANSWER)
        }
    }

    @Test
    fun raggedBoardsAndUnknownTilesAreMalformed() {
        val ragged = listOf("..\n...", "...\n..", "..\n\n..")
        val unknown = listOf("x", "f7\nLJ", ". .\n...", " ..\n ..", "..\n..  ", "+-", "F7\rLJ")
        for (board in ragged + unknown) day09.expectError(board, ErrorKind.MALFORMED)
    }

    /** The neighbours and the rule against small circuits do not decide these boards; it takes guesses. */
    @Test
    fun boardsThatNeedGuesses() {
        val oneCircuit =
            listOf("F..-.7\n|.....\n..F.F.\n......\n.L..J|\n.--..J", "....##\n....##\n.7..##\n....##\n..J.##\n....##")
        for (board in oneCircuit) {
            assertTrue(needsGuesses(board), board)
            assertTrue(partTwo.reference.outcome(board) is Outcome.Answer, board)
            partTwo.expectAgreement(board)
        }
        // Each room has a tile of one colour too many, but together they are balanced.
        val twoRooms = List(5) { ".....##....." }.joinToString("\n")
        for (board in listOf(emptyBoard(4), twoRooms)) {
            assertTrue(needsGuesses(board), board)
            partTwo.expectError(board, ErrorKind.NO_ANSWER, naiveMayRefuse = true)
        }
    }

    @Test
    fun aDeepSearch() {
        val board = emptyBoard(100)
        partTwo.expectError(board, ErrorKind.NO_ANSWER, naiveMayRefuse = true)
        assertTrue(needsGuesses(board, 1_000))
    }

    @Test
    fun aSearchThatTakesTooManyGuessesIsUnsupported() {
        // However far apart the rooms are: a guess must not walk through the wall between them.
        for (distance in listOf(2, 10_000)) {
            val twoRooms = List(7) { "......." + "#".repeat(distance) + "......." }.joinToString("\n")
            partTwo.expectError(twoRooms, ErrorKind.UNSUPPORTED)
        }
    }

    @Test
    fun versionsAgreeOnDamagedCircuits() {
        val random = Random(9)
        var answers = 0
        repeat(1_000) {
            val (repaired, printTime) = randomCircuit(random, blocks = 3)
            day09.expect(repaired, printTime)
            val damaged = damage(repaired, random.nextDouble(0.4, 1.0), random)
            day09.expectAgreement(damaged)
            if (hasAnswer(damaged, printTime)) answers++
        }
        assertTrue(answers in 300..900, "$answers boards with one circuit")
    }

    /** Too large for the naive version, but the circuit is known. */
    @Test
    fun largerDamagedCircuits() {
        val random = Random(11)
        var answers = 0
        var answersAfterGuesses = 0
        repeat(1_000) {
            val (repaired, printTime) = randomCircuit(random, blocks = 6)
            val damaged = damage(repaired, random.nextDouble(0.4, 0.8), random)
            if (!hasAnswer(damaged, printTime)) return@repeat
            answers++
            if (needsGuesses(damaged)) answersAfterGuesses++
        }
        assertTrue(answers >= 300 && answersAfterGuesses >= 3, "$answers answers, $answersAfterGuesses after guesses")
    }

    @Test
    fun versionsAgreeOnRandomTiles() {
        val random = Random(10)
        repeat(3_000) {
            // Mostly damaged tiles, or nearly every board would contradict itself.
            val tiles = ".".repeat(random.nextInt(5, 60)) + "#|-F7LJ"
            val width = random.nextInt(1, 7)
            val rows = List(random.nextInt(1, 7)) { List(width) { tiles.random(random) }.joinToString("") }
            day09.expectAgreement(rows.joinToString("\n"))
        }
    }

    @Test
    fun acceptedAnswers() = day09.expectAcceptedAnswers()

    /** Part two either finds the circuit the board was made from, or there is more than one. */
    private fun hasAnswer(damaged: String, printTime: Long): Boolean {
        val outcome = partTwo.reference.outcome(damaged)
        if (outcome == Outcome.Failure(ErrorKind.NO_ANSWER)) return false
        assertEquals(Outcome.Answer("$printTime"), outcome, damaged)
        return true
    }

    private fun needsGuesses(board: String, moreThan: Int = 0): Boolean =
        Version("limited") { partTwo(it, guessLimit = moreThan) }.outcome(board) ==
            Outcome.Failure(ErrorKind.UNSUPPORTED)

    private fun damage(board: String, share: Double, random: Random) =
        board.map { if (it in "|-F7LJ" && random.nextDouble() < share) '.' else it }.joinToString("")

    private fun emptyBoard(size: Int) = List(size) { ".".repeat(size) }.joinToString("\n")
}

/** The tile and the base print time for the two sides a trace connects: up, down, left, right. */
private val shapes = mapOf(
    setOf('U', 'D') to ('|' to 2),
    setOf('L', 'R') to ('-' to 3),
    setOf('D', 'R') to ('F' to 5),
    setOf('D', 'L') to ('7' to 7),
    setOf('U', 'R') to ('L' to 11),
    setOf('U', 'L') to ('J' to 13),
)

/**
 * A board with its print time: the outline of a random tree on a grid of [blocks] × [blocks] blocks, each of 2 × 2
 * tiles, is a circuit through all of their tiles. Blocks the tree does not reach stay obstructions.
 */
private fun randomCircuit(random: Random, blocks: Int): Pair<String, Long> {
    // The blocks the tree joins, both ways.
    val branches = HashSet<Pair<Pair<Int, Int>, Pair<Int, Int>>>()
    val reached = mutableListOf(random.nextInt(blocks) to random.nextInt(blocks))
    repeat(random.nextInt(4 * blocks * blocks)) {
        val from = reached.random(random)
        val (row, column) = from
        val to = listOf(row - 1 to column, row + 1 to column, row to column - 1, row to column + 1).random(random)
        if (to.first in 0..<blocks && to.second in 0..<blocks && to !in reached) {
            reached += to
            branches += from to to
            branches += to to from
        }
    }
    var printTime = 0L
    val rows = List(2 * blocks) { row ->
        List(2 * blocks) { column ->
            val block = row / 2 to column / 2
            val (up, left) = (row % 2 == 0) to (column % 2 == 0)
            val leavesVertically = block to (block.first + (if (up) -1 else 1) to block.second) in branches
            val leavesHorizontally = block to (block.first to block.second + (if (left) -1 else 1)) in branches
            // Each way out of the block replaces the connection to the next tile along that edge of the block.
            val oneSide = if (leavesVertically) (if (up) 'U' else 'D') else (if (left) 'R' else 'L')
            val otherSide = if (leavesHorizontally) (if (left) 'L' else 'R') else (if (up) 'D' else 'U')
            val (tile, time) = if (block !in reached) '#' to 0 else shapes.getValue(setOf(oneSide, otherSide))
            printTime += time.toLong() * (1 + row + 1000 * column)
            tile
        }.joinToString("")
    }
    return rows.joinToString("\n") to printTime
}
