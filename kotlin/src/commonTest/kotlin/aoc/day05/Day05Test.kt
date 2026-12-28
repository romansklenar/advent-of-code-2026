package aoc.day05

import aoc.Data
import aoc.ErrorKind
import aoc.expect
import aoc.expectAcceptedAnswers
import aoc.expectAgreement
import aoc.expectError
import kotlin.random.Random
import kotlin.test.Test

class Day05Test {
    private val partOne = day05.parts[0]
    private val partTwo = day05.parts[1]

    @Test
    fun example() {
        partOne.expect(Data.example(5), 4268)
        partTwo.expect(Data.example(5), 35332647)
    }

    @Test
    fun appendingReplacesAShownZero() {
        partOne.expect("[3]", 3 + 33 + 333)
        partTwo.expect("[3]", 3 + 33 + 333 + 3333)
        day05.expect("[0]", 0)
        // Leading zeros count only after another number.
        partOne.expect("[05]", 5 + 505 + 50505)
        partTwo.expect("[05]", 5 + 505)
        partTwo.expect("[00000000000000000000001]", 1)
    }

    /** All values of at most three presses, in the order of their first press. */
    @Test
    fun everyKindOfButton() {
        partOne.expect("[123] [*11]", 123 + 123123 + 1353 + 123123123 + 1354353 + 1353123 + 14883)
        partOne.expect("[118] [/7]", 118 + 118118 + 16 + 118118118 + 16874 + 16118 + 2)
        partOne.expect("[101] [1->8]", 101 + 101101 + 808 + 101101101 + 808808 + 808101)
        partOne.expect("[123] [oct]", 123 + 123123 + 173 + 123123123 + 360363 + 173123 + 255)
        partOne.expect("[26] [bksp]", 26 + 2626 + 2 + 262626 + 262 + 226)
        for (label in listOf("*11", "*0", "/7", "1->8", "oct", "bksp")) day05.expect("[$label]", 0)
    }

    @Test
    fun replacements() {
        day05.expect("[0->8]", 8)
        // From left to right without overlaps: 111 becomes 21, not 12.
        partTwo.expect("[111] [11->2]", 111 + 21)
        // What was put in is not replaced again.
        partTwo.expect("[12] [2->12]", 12 + 1212 + 112 + 1112)
        // Leading zeros count on both sides, but vanish at the start of the result.
        partTwo.expect("[1001] [00->2]", 1001 + 121)
        partOne.expect("[1] [1->05]", 1 + 11 + 5 + 111 + 505 + 51)
        partOne.expect("[101] [1->0]", 101 + 101101 + 101101101)
    }

    @Test
    fun aPressBeyondFourDigitsDoesNothingInPartTwo() {
        partTwo.expect("[9999]", 9999)
        partTwo.expect("[10000]", 0)
        partTwo.expect("[4096] [*2]", 4096 + 8192)
        // 5000 cannot be doubled, but divided to 1, which can be: 1, 2, 4, ... 8192.
        partTwo.expect("[5000] [*2] [/5000]", 5000 + 16383)
    }

    @Test
    fun partOneHasNoDisplayLimit() {
        partOne.expect("[10000]", 10000 + 1000010000 + 100001000010000)
        // Small values are reached through a large one.
        partOne.expect("[60000] [/30000]", 60000 + 6000060000 + 2 + 600006000060000 + 200002 + 260000)
        partTwo.expect("[60000] [/30000]", 0)
    }

    @Test
    fun withoutButtonsOnlyZeroIsReached() {
        for (input in listOf("", " \r\n\n")) day05.expect(input, 0)
    }

    @Test
    fun anyWhitespaceSeparatesButtons() = partTwo.expect("\r\n [1]\t[*1]\r\n\n[/1]\n[1]", 1234)

    @Test
    fun malformedButtons() {
        val notButtons = listOf("9", "[9", "9]", "[", "[]", "[[9]]", "[9][9]", "[* 2]", "[x]", "[OCT]", "[*oct]", "[٣]")
        val badOperands = listOf("[*]", "[/]", "[*x]", "[/x]", "[->]", "[->1]", "[1->]", "[1->x]", "[1->2->3]")
        val signs = listOf("[+7]", "[-7]", "[*+2]", "[*-2]", "[/+2]", "[/-2]", "[+1->2]", "[1->-2]")
        for (word in notButtons + badOperands + signs + "[/0]" + "[/00]") {
            day05.expectError("[1] $word", ErrorKind.MALFORMED)
        }
    }

    @Test
    fun anOperandBeyondLongIsMalformed() {
        for (label in listOf(BEYOND, "*$BEYOND", "/$BEYOND", "$BEYOND->1", "1->$BEYOND")) {
            // Malformed also where the first button alone would be unsupported.
            day05.expectError("[${Long.MAX_VALUE}] [$label]", ErrorKind.MALFORMED)
        }
    }

    /** Each input overflows by one kind of button only; for part two that is beyond the display. */
    @Test
    fun aValueBeyondLongIsUnsupportedInPartOneOnly() {
        val inputs = mapOf(
            "[1234567]" to 0,
            "[${Long.MAX_VALUE}]" to 0,
            // 922337203685477580 fits, and one more digit does not, but only just.
            "[0->1] [1->922337203685477580] [580->5808]" to 1,
            "[0->9] [*4294967296]" to 9,
            // 3 times this wraps around to 2.
            "[3] [*6148914691236517206]" to 3702,
            "[1] [1->10000000000]" to 1234,
            "[0->444444444444444444] [oct]" to 0,
        )
        for ((input, sumOfPartTwo) in inputs) {
            partOne.expectError(input, ErrorKind.UNSUPPORTED)
            partTwo.expect(input, sumOfPartTwo)
        }
    }

    @Test
    fun aSumBeyondLongIsUnsupported() {
        partOne.expect("[0->9111111111111111111]", 9111111111111111111)
        partOne.expectError("[0->9111111111111111111] [/2]", ErrorKind.UNSUPPORTED)
    }

    @Test
    fun manyButtons() {
        partOne.expect("[1] ".repeat(1_000), 1 + 11 + 111, naiveMayRefuse = true)
        // Every sequence gives another value: with 99 buttons just below a million of them, with 100 just above.
        fun different(count: Int) = (100..<100 + count).joinToString(" ") { "[$it]" }
        val sum = (100L..198L).sum()
        partOne.expect(different(99), sum * (1 + 99 * 1_001L + 99 * 99 * 1_001_001L), naiveMayRefuse = true)
        partOne.expectError(different(100), ErrorKind.UNSUPPORTED)
    }

    @Test
    fun versionsAgreeOnRandomButtons() {
        val random = Random(5)
        repeat(300) { day05.expectAgreement(randomButtons(random, longest = 3)) }
        // Long operands: about a quarter of these overflow.
        repeat(1_000) { partOne.expectAgreement(randomButtons(random, longest = 9)) }
    }

    /** Few different digits, so that replacements often match. */
    private fun randomButtons(random: Random, longest: Int): String {
        fun digits() = List(random.nextInt(1, longest + 1)) { "0129".random(random) }.joinToString("")
        return List(random.nextInt(6)) {
            when (random.nextInt(8)) {
                0, 1 -> "[${digits()}]"
                2 -> "[*${digits()}]"
                3 -> "[/1${digits()}]"
                4, 5 -> "[${digits().take(2)}->${digits()}]"
                6 -> "[oct]"
                else -> "[bksp]"
            }
        }.joinToString(" ")
    }

    @Test
    fun acceptedAnswers() = day05.expectAcceptedAnswers()

    private companion object {
        /** One more than the largest Long. */
        const val BEYOND = "9223372036854775808"
    }
}
