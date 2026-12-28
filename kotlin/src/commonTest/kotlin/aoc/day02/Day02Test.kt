package aoc.day02

import aoc.Data
import aoc.ErrorKind
import aoc.Outcome
import aoc.expect
import aoc.expectAcceptedAnswers
import aoc.expectAgreement
import aoc.expectError
import kotlin.random.Random
import kotlin.test.Test
import kotlin.test.assertEquals

class Day02Test {
    private val partOne = day02.parts[0]
    private val partTwo = day02.parts[1]

    @Test
    fun examples() {
        partOne.expect(Data.example(2), 16)
        partOne.expect("roygbv", 11)
        partOne.expect("vbgyor", 30)
        partOne.expect("vvvvvv", 35)
        partTwo.expect(Data.example(2, extra = 2), 32)
        partTwo.expect("vrvbvg", 33)
        partTwo.expect("groovyyoyo", 55)
        partTwo.expect("roygbvroygbvroygbv", 103)
    }

    @Test
    fun aSingleInstructionTravelsToItsColour() {
        for ((colour, distance) in listOf("o" to 1, "y" to 2, "g" to 3, "b" to 4, "v" to 5, "r" to 6)) {
            day02.expect(colour, distance)
        }
    }

    @Test
    fun onlyRedTravelsWholeLaps() = day02.expect("rrrr", 4 * 6)

    @Test
    fun anEmptyProgramTravelsNowhere() {
        for (input in listOf("", "\n", " \r\n\t\n")) day02.expect(input, 0)
    }

    @Test
    fun whitespaceIsSkippedAnywhere() {
        partOne.expect(" ob\r\nb\t\u000Cv b\n\n", 16)
        partTwo.expect(" ry\r\nb\t\u000Cr yb\n\n", 32)
    }

    @Test
    fun anythingElseIsMalformed() {
        // Capitals, digits, a vertical tab, NUL, a no-break space, a combining accent, a surrogate pair.
        for (other in listOf("x", "R", "1", ",", "\u000B", "\u0000", "\u00A0", "\u0301", "\uD83D\uDE00")) {
            day02.expectError(other, ErrorKind.MALFORMED)
            day02.expectError("ro${other}y\n", ErrorKind.MALFORMED)
        }
    }

    @Test
    fun theNaivePartTwoRefusesLongPrograms() {
        val longest = "o".repeat(10_000)
        partTwo.expect(longest, 10_000 * 6 - 5)
        partTwo.expect(longest + "o", 10_001 * 6 - 5, naiveMayRefuse = true)
        assertEquals(Outcome.Failure(ErrorKind.UNSUPPORTED), partTwo.naive?.outcome(longest + "o"))
        partTwo.expectError(longest + "ox", ErrorKind.MALFORMED)
    }

    @Test
    fun versionsAgreeOnEveryShortProgram() {
        var programs = listOf("")
        repeat(5) {
            programs = programs.flatMap { program -> "roygbv".map { program + it } }
            programs.forEach { day02.expectAgreement(it) }
        }
    }

    @Test
    fun versionsAgreeOnRandomPrograms() {
        val random = Random(2)
        repeat(500) {
            // Often only a few colours, so that the last one used differs.
            val colours = "roygbv".toList().shuffled(random).take(random.nextInt(1, 7))
            val program = List(random.nextInt(100)) { colours.random(random) }
            day02.expectAgreement(program.joinToString(""))
        }
    }

    @Test
    fun acceptedAnswers() = day02.expectAcceptedAnswers()
}
