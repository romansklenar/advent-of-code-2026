package aoc.day04

import aoc.Data
import aoc.ErrorKind
import aoc.expect
import aoc.expectAcceptedAnswers
import aoc.expectAgreement
import aoc.expectError
import kotlin.random.Random
import kotlin.test.Test

class Day04Test {
    private val partOne = day04.parts[0]
    private val partTwo = day04.parts[1]

    @Test
    fun examples() {
        partOne.expect(Data.example(4), 16)
        partTwo.expect(Data.example(4, 2), 16)
    }

    @Test
    fun singleBarcodes() {
        for ((barcode, count) in listOf("g" to 1, "?" to 1, "???" to 1, "bbb" to 1, "vy" to 2, "vyvyv" to 2)) {
            day04.expect(barcode, count)
        }
    }

    @Test
    fun anIllegibleColourDoesNotConnectTwoDifferentOnes() {
        for ((barcode, count) in listOf("?rg" to 2, "r?g" to 3, "r?r?g" to 3, "?r?r" to 1, "r??????g" to 2)) {
            day04.expect(barcode, count)
        }
    }

    @Test
    fun aListCanBeAsLongAsTheBarcode() = day04.expect("r".repeat(1_500) + "g", 1_501)

    @Test
    fun joiningTheLinesChangesTheAnswer() {
        partOne.expect("rg\nrg\nr", 5)
        partTwo.expect("rg\nrg\nr", 2)
        partOne.expect("r\ng", 2)
        partOne.expect("rr\ng", 2)
        partTwo.expect("rr\ng", 3)
    }

    @Test
    fun blankLinesAndWhitespaceAroundALineAreIgnored() {
        partOne.expect("\r\n  rg \r\n\t\r\n\tr\t\n\n", 3)
        partTwo.expect("\r\n  rg \r\n\t\r\n\tr\t\n\n", 2)
    }

    @Test
    fun withoutBarcodesTheSumIsZeroButThereIsNothingToPrint() {
        for (input in listOf("", " \r\n\n")) {
            partOne.expect(input, 0)
            partTwo.expectError(input, ErrorKind.NO_ANSWER)
        }
    }

    @Test
    fun otherCharactersAreMalformed() {
        // Also whitespace inside a line, and a \r that does not end one.
        for (line in listOf("x", "R", "r1", "r-g", "é", "r g", "r\tg", "r\rg", "r\u00a0")) {
            day04.expectError(line, ErrorKind.MALFORMED)
            day04.expectError("rg\n$line\nrg", ErrorKind.MALFORMED)
        }
    }

    @Test
    fun versionsAgreeOnRandomDocuments() {
        val random = Random(4)
        repeat(1_000) { day04.expectAgreement(document(random)) }
    }

    /**
     * The print of a short list, partly illegible and at times with a wrong colour, cut into lines. Independent
     * random colours would nearly always need a list about as long as the barcode.
     */
    private fun document(random: Random): String {
        val instructions = List(random.nextInt(1, 12)) { "roygbv".random(random) }
        val illegible = random.nextDouble()
        val wrong = if (random.nextBoolean()) 0.03 else 0.0
        return buildString {
            for (position in 0..<random.nextInt(1, 80)) {
                val colour = if (random.nextDouble() < wrong) 'v' else instructions[position % instructions.size]
                append(if (random.nextDouble() < illegible) '?' else colour)
                if (random.nextInt(10) == 0) append('\n')
            }
        }
    }

    @Test
    fun acceptedAnswers() = day04.expectAcceptedAnswers()
}
