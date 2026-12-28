package aoc.day10

import aoc.Data
import aoc.ErrorKind
import aoc.Outcome
import aoc.Part
import aoc.expect
import aoc.expectAcceptedAnswers
import aoc.expectAgreement
import aoc.expectError
import kotlin.random.Random
import kotlin.test.Test
import kotlin.test.assertTrue

private const val SHELTER = 'S'

class Day10Test {
    private val partOne = day10.parts[0]
    private val partTwo = day10.parts[1]

    @Test
    fun example() {
        partOne.expect(Data.example(10), 48384)
        partTwo.expect(Data.example(10), 21 * 16 * 34)
    }

    @Test
    fun everyRegionOfTheExample() {
        val regions = Data.example(10).trim().split("\n\n")
        for ((region, answer) in regions.zip(listOf(28, 36, 48))) partOne.expect(region, answer)
        for ((region, answer) in regions.zip(listOf(21, 16, 34))) partTwo.expect(region, answer)
    }

    @Test
    fun oneRobotTakesTheNearestShelter() {
        day10.expect("S...@..S", 3)
        day10.expect("@.S", 2)
    }

    @Test
    fun broadcastsMoveAllRobots() {
        val asOne = compartments("@.S", "@.S")
        partOne.expect(asOne, 4)
        partTwo.expect(asOne, 2)

        val firstWaitsAtTheWall = compartments("@.S", "@....S")
        partOne.expect(firstWaitsAtTheWall, 7)
        partTwo.expect(firstWaitsAtTheWall, 5)

        val secondLeavesItsShelterAndReturns = compartments("@.S.", "@S.")
        partOne.expect(secondLeavesItsShelterAndReturns, 3)
        partTwo.expect(secondLeavesItsShelterAndReturns, 4)

        val neverTogether = compartments("@S", "S@")
        partOne.expect(neverTogether, 2)
        partTwo.expectError(neverTogether, ErrorKind.NO_ANSWER)
    }

    @Test
    fun aRobotWithoutAShelterHasNoAnswer() {
        for (input in listOf("@", "@..", "@.#S", "@.#S@", "@S\n\n@.")) day10.expectError(input, ErrorKind.NO_ANSWER)
    }

    @Test
    fun anInputWithoutARegionHasNoAnswer() {
        for (input in listOf("", "\n", " \r\n\r\n")) day10.expectError(input, ErrorKind.NO_ANSWER)
    }

    @Test
    fun aRegionWithoutRobotsNeedsNothing() {
        day10.expect("#.S#", 0)
        day10.expect("@.S\n\n#", 0)
        day10.expectError("#\n\n@.", ErrorKind.NO_ANSWER)
    }

    @Test
    fun robotsInOneCompartmentAreUnsupported() {
        for (input in listOf("@@SS", "S@.@S", "@S\n\n@.@", "@.\n.@", "@#@@S")) {
            day10.expectError(
                input,
                ErrorKind.UNSUPPORTED,
            )
        }
    }

    @Test
    fun everythingOutsideTheRowsIsCrystal() {
        day10.expect("@\n..S\n.", 3)
        day10.expect("...S\n.\n@", 5)
        // The short row in the middle leaves no way down on the right.
        day10.expect("...@\n.\n...S", 8)
    }

    @Test
    fun unevenRowsAreNotPaddedInMemory() {
        val length = 50_000
        val wideAndTall = "@" + ".".repeat(length - 1) + "S" + "\n#".repeat(length)
        day10.expect(wideAndTall, length)
    }

    @Test
    fun lineEndingsAndBlankLines() {
        day10.expect("\r\n@.S\r\n###\r\n\r\n \r\n\r\n@..S  \r\n", 6)
    }

    @Test
    fun otherCharactersAreMalformed() {
        for (input in listOf("x", "@.s", " @S", "@ S", "@\tS", "@S\n\n0")) day10.expectError(input, ErrorKind.MALFORMED)
        // Malformed even where there would be no answer, or no support, either.
        day10.expectError("@.\n\n@@\n\nx", ErrorKind.MALFORMED)
    }

    @Test
    fun aProductBeyondLongIsUnsupported() {
        fun regions(count: Int) = List(count) { "@.S" }.joinToString("\n\n")
        day10.expect(regions(62), 1L shl 62)
        day10.expectError(regions(63), ErrorKind.UNSUPPORTED)
    }

    @Test
    fun aJointPositionHasAtMost64Bits() {
        fun corridors(count: Int, corridor: String) = compartments(*Array(count) { corridor })
        partTwo.expect(corridors(64, "@S"), 1, naiveMayRefuse = true)
        partTwo.expect(corridors(32, "@..S"), 3, naiveMayRefuse = true)
        partTwo.expectError(corridors(65, "@S"), ErrorKind.UNSUPPORTED)
        partTwo.expectError(corridors(33, "@..S"), ErrorKind.UNSUPPORTED)
        partTwo.expectError(corridors(65, "@S") + "\n\n@.", ErrorKind.UNSUPPORTED)
        partOne.expect(corridors(65, "@S"), 65, naiveMayRefuse = true)
    }

    @Test
    fun theLimitsCountAllRegionsTogether() {
        // Every region stores three positions of one robot.
        fun regions(count: Int) = List(count) { "@.S" }.joinToString("\n\n")

        fun limited(limit: Int) = Part(
            naive = { partTwoNaive(it, limit.toLong()) },
            reference = { partTwo(it, limit) },
            best = { partTwoBest(it, limit) },
        )
        limited(3).expect(regions(1), 2)
        limited(2).expectError(regions(1), ErrorKind.UNSUPPORTED)
        limited(30).expect(regions(10), 1 shl 10)
        limited(29).expectError(regions(10), ErrorKind.UNSUPPORTED)
    }

    @Test
    fun largeCompartmentsWithNearShelters() {
        // Too large for a table of the pair, and together for the arrays of the best version.
        val corridor = "@S" + ".".repeat(1_100)
        val regions = List(12) { compartments(corridor, corridor) }.joinToString("\n\n")
        partOne.expect(regions, 1 shl 12, naiveMayRefuse = true)
        partTwo.expect(regions, 1, naiveMayRefuse = true)
    }

    @Test
    fun theNaiveSearchRefusesBeforeItStarts() {
        // Two broadcasts would do, but the robots could stand in 3^40 ways.
        val manyRobots = compartments(*Array(20) { "@.S" })
        for (part in day10.parts) {
            assertTrue(part.naive?.outcome(manyRobots) == Outcome.Failure(ErrorKind.UNSUPPORTED))
        }
        partTwo.expect(manyRobots, 2, naiveMayRefuse = true)
    }

    @Test
    fun versionsAgreeOnRandomRegions() {
        val random = Random(10)
        var answers = 0
        repeat(400) {
            val regions = List(random.nextInt(1, 3)) { random.region(robots = random.nextInt(1, 5), side = 3) }
            val input = regions.joinToString("\n\n")
            day10.expectAgreement(input)
            if (partTwo.reference.outcome(input) is Outcome.Answer) answers++
        }
        assertTrue(answers in 100..300, "$answers of 400 have an answer: too one-sided")
    }

    @Test
    fun versionsAgreeOnLargerCompartments() {
        val random = Random(11)
        repeat(20) { day10.expectAgreement(random.region(robots = 2, side = 13)) }
    }

    @Test
    fun versionsAgreeOnManyRobots() {
        val random = Random(12)
        val outcomes = List(20) { random.region(robots = 8, side = 3) }.map { input ->
            // Too many for the naive version, which refuses.
            partTwo.outcomes(input).values.distinct().also { assertTrue(it.size == 1, input) }.single()
        }
        assertTrue(outcomes.count { it is Outcome.Answer } >= 5)
    }

    @Test
    fun acceptedAnswers() = day10.expectAcceptedAnswers()

    /** A region of one-row compartments. */
    private fun compartments(vararg rows: String) = rows.joinToString("\n#\n")

    /**
     * Square compartments below each other, a quarter of the tiles crystals. In half of the regions the shelters are
     * where the same random walk leads all robots, so that there often is an answer.
     */
    private fun Random.region(robots: Int, side: Int): String {
        val walk = if (nextBoolean()) List(4 * side) { listOf(-1 to 0, 1 to 0, 0 to -1, 0 to 1).random(this) } else null

        // The robot covers the shelter where the walk ends on its start; then another compartment is drawn.
        fun compartment() = generateSequence { compartment(side, walk) }.first { SHELTER in it }
        return List(robots) { compartment() }.joinToString("\n#\n")
    }

    private fun Random.compartment(side: Int, walk: List<Pair<Int, Int>>?): String {
        val rows = List(side) { CharArray(side) { if (nextInt(4) == 0) '#' else '.' } }
        val start = nextInt(side) to nextInt(side)
        rows[start.first][start.second] = '.'
        val end = walk?.fold(start) { (row, column), (down, right) ->
            val isOpen = rows.getOrNull(row + down)?.getOrNull(column + right) == '.'
            if (isOpen) row + down to column + right else row to column
        } ?: (nextInt(side) to nextInt(side))
        rows[end.first][end.second] = SHELTER
        rows[start.first][start.second] = '@'
        return rows.joinToString("\n") { it.concatToString() }
    }
}
