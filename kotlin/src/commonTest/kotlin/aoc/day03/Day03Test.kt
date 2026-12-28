package aoc.day03

import aoc.Data
import aoc.ErrorKind
import aoc.expect
import aoc.expectAcceptedAnswers
import aoc.expectAgreement
import aoc.expectError
import kotlin.math.min
import kotlin.random.Random
import kotlin.test.Test

class Day03Test {
    private val partOne = day03.parts[0]
    private val partTwo = day03.parts[1]

    @Test
    fun example() {
        partOne.expect(Data.example(3), 5)
        // The five of part one and the tilted one through the middle of each side.
        partTwo.expect(Data.example(3), 6)
    }

    @Test
    fun onlyPartTwoCountsTiltedSquares() {
        // The side goes 2 right and 1 down, and the mirror image of the square.
        for (map in listOf(".#..\n...#\n#...\n..#.", "..#.\n#...\n...#\n.#..")) {
            partOne.expect(map, 0)
            partTwo.expect(map, 1)
        }
    }

    @Test
    fun otherShapesAreNotSquares() {
        val rectangle = "#..#\n....\n#..#"
        val parallelogram = "##..\n.##."
        val threeCorners = "#.#\n...\n#.."
        val rhombus = "..#..\n#...#\n..#.."
        for (map in listOf(rectangle, parallelogram, threeCorners, rhombus)) day03.expect(map, 0)
    }

    @Test
    fun cornersOffTheMapAreNoTrees() {
        // A tilted square with its last corner off the left, right, lower or upper edge.
        for (map in listOf("#.\n.#\n#.", ".#\n#.\n.#", ".#.\n#.#", "#.#\n.#.")) day03.expect(map, 0)
    }

    @Test
    fun fullMapsMatchTheFormula() {
        for ((height, width) in listOf(1 to 1, 1 to 9, 9 to 1, 2 to 2, 4 to 7, 7 to 4, 10 to 10)) {
            val map = List(height) { "#".repeat(width) }.joinToString("\n")
            // An upright box of s + 1 cells a side holds s squares, one of them upright.
            val boxes = (1..<min(height, width)).associateWith { (height - it) * (width - it) }
            partOne.expect(map, boxes.values.sum())
            partTwo.expect(map, boxes.entries.sumOf { (side, count) -> side * count })
        }
    }

    @Test
    fun withoutSquaresTheAnswerIsZero() {
        for (map in listOf(".", "#", "...\n...", "####", "#\n#\n#")) day03.expect(map, 0)
    }

    @Test
    fun withoutAMapThereIsNoAnswer() {
        for (input in listOf("", " \r\n\n")) day03.expectError(input, ErrorKind.NO_ANSWER)
    }

    @Test
    fun whitespaceAroundRowsIsIgnored() = day03.expect("\r\n  ##\r\n\r\n##  \n", 1)

    @Test
    fun raggedOrUnknownCellsAreMalformed() {
        for (map in listOf("##\n##\n#", "#\n##\n##", "##\n##\n...", "##\n#x", "##\n#O\n##", "##\n# #", "x")) {
            day03.expectError(map, ErrorKind.MALFORMED)
        }
        // A width × height grid for this would hold 10^10 cells.
        day03.expectError("#".repeat(100_000) + "\n.".repeat(100_000), ErrorKind.MALFORMED)
    }

    @Test
    fun versionsAgreeOnRandomMaps() {
        val random = Random(3)
        repeat(1_000) {
            val width = random.nextInt(1, 13)
            val density = random.nextDouble()
            val rows = List(random.nextInt(1, 13)) {
                CharArray(width) { if (random.nextDouble() < density) '#' else '.' }.concatToString()
            }
            day03.expectAgreement(rows.joinToString("\n"))
        }
    }

    @Test
    fun acceptedAnswers() = day03.expectAcceptedAnswers()
}
