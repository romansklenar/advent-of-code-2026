package aoc.day06

import aoc.Data
import aoc.ErrorKind
import aoc.Part
import aoc.expect
import aoc.expectAcceptedAnswers
import aoc.expectAgreement
import aoc.expectError
import kotlin.random.Random
import kotlin.test.Test

private val exampleAnchors = mapOf(1L to Point(11, 20), 2L to Point(10, 22), 3L to Point(12, 20))

private typealias Wire = Pair<Long, Long>

class Day06Test {
    private val partOne = day06.parts[0]
    private val partTwo = day06.parts[1]

    /** Part two with other anchors and another wanted light. */
    private fun locating(wanted: Long, anchors: Map<Long, Point>) = Part(
        naive = { untangleNaive(it).locate(anchors, wanted) },
        reference = { untangle(it).locate(anchors, wanted) },
    )

    /** The wires of lights that lie in these rows. */
    private fun wiresOf(rows: List<List<Long>>): List<Wire> {
        val columns = rows.first().indices.map { x -> rows.map { it[x] } }
        return (rows + columns).flatMap { it.zipWithNext() }
    }

    /** Lights 1, 2, 3, … row by row. */
    private fun numbered(width: Int, height: Int = width) =
        List(height) { y -> List(width) { x -> y * width + x + 1L } }

    private fun List<Wire>.toInput() = joinToString("\n") { (one, other) -> "$one-$other" }

    @Test
    fun example() {
        partOne.expect(Data.example(6), 6)
        locating(7, exampleAnchors).expect(Data.example(6), "12,22")
        // The example has no light 2026.
        partTwo.expectError(Data.example(6), ErrorKind.NO_ANSWER)
    }

    @Test
    fun everyLightOfTheExampleHasItsPlace() {
        // The drawing of the puzzle, turned onto the anchors.
        val rows = listOf(listOf(4L, 1L, 3L), listOf(9L, 6L, 8L), listOf(2L, 5L, 7L))
        for ((y, row) in rows.withIndex()) {
            for ((x, id) in row.withIndex()) {
                locating(id, exampleAnchors).expect(Data.example(6), "${10 + x},${20 + y}")
            }
        }
    }

    @Test
    fun anEvenSideHasNoMiddleButPlaces() {
        for (side in listOf(2, 4)) {
            val input = wiresOf(numbered(side)).toInput()
            partOne.expectError(input, ErrorKind.NO_ANSWER)
            val anchors = mapOf(1L to Point(0, 0), 2L to Point(0, 1), side + 1L to Point(1, 0))
            locating(side + 2L, anchors).expect(input, "1,1")
        }
    }

    @Test
    fun withoutLightsThereIsNoAnswer() {
        for (input in listOf("", " \n\r\n")) day06.expectError(input, ErrorKind.NO_ANSWER)
    }

    @Test
    fun missingLightsHaveNoAnswer() {
        locating(10, exampleAnchors).expectError(Data.example(6), ErrorKind.NO_ANSWER)
        locating(7, exampleAnchors + (10L to Point(13, 20))).expectError(Data.example(6), ErrorKind.NO_ANSWER)
    }

    @Test
    fun anchorsMustGiveTheLightOnePlace() {
        val input = wiresOf(numbered(3)).toInput()
        fun expectNoAnswer(wanted: Long, vararg anchors: Pair<Long, Point>) =
            locating(wanted, mapOf(*anchors)).expectError(input, ErrorKind.NO_ANSWER)

        // In a row, so the grid may still be flipped: light 5 has two possible places, light 3 only one.
        val inARow = arrayOf(1L to Point(0, 0), 2L to Point(1, 0))
        expectNoAnswer(5, *inARow)
        locating(3, mapOf(*inARow)).expect(input, "2,0")
        locating(5, mapOf(*inARow, 4L to Point(0, -1))).expect(input, "1,-1")
        // Too far apart, on one point, scaled, tilted.
        expectNoAnswer(5, 1L to Point(0, 0), 2L to Point(2, 0), 4L to Point(0, 1))
        expectNoAnswer(5, 1L to Point(0, 0), 2L to Point(0, 0), 4L to Point(0, 0))
        expectNoAnswer(5, 1L to Point(0, 0), 2L to Point(2, 0), 4L to Point(0, 2))
        expectNoAnswer(5, 1L to Point(0, 0), 2L to Point(1, 1), 4L to Point(-1, 1))
    }

    @Test
    fun repeatedWiresCountOnce() {
        val wires = wiresOf(numbered(3))
        partOne.expect((wires + wires + wires.map { (one, other) -> other to one }).toInput(), 5)
        partOne.expect("1-2,2,4\r\n\r\n 3-2,6,2 \n2-1\n 4-5,1 6-5,9,3 5-2\n8-7,5,9 9-8 7-4", 5)
    }

    @Test
    fun linesThatAreNotListsAreMalformed() {
        for (line in listOf("1", "1-", "-2", "1--2", "1-2-3", "1-2,", "1-,2", "1-2, 4", "1 - 2", "a-2", "1-b", "1-1")) {
            day06.expectError("${Data.example(6)}\n$line", ErrorKind.MALFORMED)
        }
        day06.expectError("1-9223372036854775808", ErrorKind.MALFORMED)
    }

    @Test
    fun idsMayBeAnyLong() {
        val rows = numbered(3).map { row -> row.map { Long.MAX_VALUE - it } }
        partOne.expect(wiresOf(rows).toInput(), Long.MAX_VALUE - 5)
    }

    @Test
    fun otherShapesAreMalformed() {
        val ring = (1L..9L).map { it to it % 9 + 1 }
        val torus = numbered(3).let { rows ->
            wiresOf(rows) + rows.map { it.last() to it.first() } + rows.first().zip(rows.last())
        }
        val twoGrids = wiresOf(numbered(2)) + wiresOf(numbered(2).map { row -> row.map { it + 4 } })
        val star = (2L..10L).map { 1L to it }
        val shapes = listOf(
            listOf(1L to 2L),
            listOf(1L to 2L, 2L to 3L, 3L to 1L),
            ring,
            torus,
            twoGrids,
            star,
            wiresOf(numbered(9, 1)),
            wiresOf(numbered(2, 8)),
            wiresOf(numbered(3, 4)),
        )
        for (wires in shapes) day06.expectError(wires.toInput(), ErrorKind.MALFORMED)
    }

    /** With every wire of a grid removed, every other one added, and every wire replaced by every other one. */
    @Test
    fun oneWrongWireIsMalformed() {
        for (side in 2..4) {
            val wires = wiresOf(numbered(side))
            val lights = 1L..side.toLong() * side
            val others = lights.flatMap { one -> (one + 1..lights.last).map { one to it } } - wires.toSet()
            for (wire in wires) {
                day06.expectError((wires - wire).toInput(), ErrorKind.MALFORMED)
                for (other in others) day06.expectError((wires - wire + other).toInput(), ErrorKind.MALFORMED)
            }
            for (other in others) day06.expectError((wires + other).toInput(), ErrorKind.MALFORMED)
        }
    }

    @Test
    fun randomGrids() {
        val random = Random(6)
        repeat(300) {
            val side = random.nextInt(2, 10)
            val ids = generateSequence { random.nextLong(1, 1_000) }.distinct().take(side * side).toList()
            val rows = ids.chunked(side)
            val input = wiresOf(rows).shuffled(random)
                .map { (one, other) -> if (random.nextBoolean()) one to other else other to one }
                .groupBy({ it.first }, { it.second })
                .map { (light, neighbours) -> "$light-${neighbours.joinToString(",")}" }
                .joinToString("\n")
            if (side % 2 == 1) partOne.expect(input, rows[side / 2][side / 2])

            // The rows run along either axis in either direction, and so do the columns.
            val shift = Point(random.nextInt(-99, 99), random.nextInt(-99, 99))
            val (alongRow, alongColumn) = listOf(random.nextInt(2) * 2 - 1, random.nextInt(2) * 2 - 1)
            val isTurned = random.nextBoolean()
            fun pointOf(id: Long): Point {
                val along = ids.indexOf(id) % side * alongRow
                val across = ids.indexOf(id) / side * alongColumn
                return shift + if (isTurned) Point(across, along) else Point(along, across)
            }
            val anchors = listOf(rows[0][0], rows[0][side - 1], rows[side - 1][0]).associateWith { pointOf(it) }
            val wanted = ids.random(random)
            val (x, y) = pointOf(wanted)
            locating(wanted, anchors).expect(input, "$x,$y")
        }
    }

    /** The coordinates of the puzzle's own anchors, which the examples do not contain. */
    @Test
    fun theAnchorsOfPartTwo() {
        val named = mapOf(Point(47, 30) to 1L, Point(29, 59) to 2L, Point(56, 35) to 3L, Point(40, 50) to 2026L)
        val rows = List(30) { y ->
            List(30) { x -> named[Point(29 + x, 30 + y)] ?: (10_000L + 30 * y + x) }
        }
        partTwo.expect(wiresOf(rows).toInput(), "40,50")
    }

    /** Few wires between few lights: hardly any is a grid, and all must fail in the same way. */
    @Test
    fun versionsAgreeOnRandomWiring() {
        val random = Random(2026)
        repeat(3_000) {
            val lights = random.nextLong(3, 10)
            val wires = List(random.nextInt(1, 16)) { random.nextLong(1, lights) to random.nextLong(1, lights) }
            day06.expectAgreement(wires.filter { (one, other) -> one != other }.toInput())
        }
    }

    @Test
    fun acceptedAnswers() = day06.expectAcceptedAnswers()
}
