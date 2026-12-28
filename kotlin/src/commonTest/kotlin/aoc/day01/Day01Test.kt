package aoc.day01

import aoc.Data
import aoc.ErrorKind
import aoc.expect
import aoc.expectAcceptedAnswers
import aoc.expectAgreement
import aoc.expectError
import kotlin.random.Random
import kotlin.test.Test

class Day01Test {
    private val partOne = day01.parts[0]
    private val partTwo = day01.parts[1]

    @Test
    fun example() {
        partOne.expect(Data.example(1), 186276)
        partTwo.expect(Data.example(1), 193050)
    }

    @Test
    fun onEqualCountsTheSmallerIdRanksFirst() {
        day01.expect("7 5 3 2", 2 * 3 * 5)
        day01.expect("-2 3 5 -7", -7 * -2 * 3)
        // Only the third place is tied.
        partOne.expect("9 9 9 8 8 7 5", 9 * 8 * 5)
        partTwo.expect("9 8 8 7 7 7 5 5 5", 9 * 8 * 5)
    }

    @Test
    fun fewerThanThreeDistinctIdsHaveNoAnswer() {
        for (input in listOf("", " \n\n", "4", "4 4 4", "4\n6\n4\n6")) day01.expectError(input, ErrorKind.NO_ANSWER)
    }

    @Test
    fun anyWhitespaceSeparatesIds() = day01.expect("\r\n 2\r\n\r\n+3\t-5 \n", 2 * 3 * -5)

    @Test
    fun wordsThatAreNotNumbersAreMalformed() {
        for (word in listOf("x", "4x", "4.5", "4,5", "-", "9223372036854775808")) {
            day01.expectError("1 2 3 $word", ErrorKind.MALFORMED)
        }
        // Malformed even where there would be no answer either.
        day01.expectError("x", ErrorKind.MALFORMED)
    }

    @Test
    fun aProductBeyondLongIsUnsupported() {
        day01.expect("1 2 ${Long.MIN_VALUE / 2}", Long.MIN_VALUE)
        for (ids in listOf("3 2097152 4398046511104", "4294967296 4294967297 1", "-1 1 ${Long.MIN_VALUE}")) {
            day01.expectError(ids, ErrorKind.UNSUPPORTED)
        }
        // Multiplied in rank order, so a zero helps only when it comes before the overflow.
        val hugeTwiceZeroOnce = "0 ${Long.MAX_VALUE} ${Long.MAX_VALUE} ${Long.MIN_VALUE} ${Long.MIN_VALUE}"
        partOne.expectError(hugeTwiceZeroOnce, ErrorKind.UNSUPPORTED)
        partTwo.expect(hugeTwiceZeroOnce, 0)
    }

    @Test
    fun versionsAgreeOnRandomLists() {
        val random = Random(1)
        repeat(1_000) {
            // Few different IDs, so that equal counts are common and some lists have fewer than three.
            val largest = random.nextInt(1, 20)
            val ids = List(random.nextInt(60)) { random.nextInt(-largest, largest + 1) }
            day01.expectAgreement(ids.joinToString("\n"))
        }
    }

    @Test
    fun acceptedAnswers() = day01.expectAcceptedAnswers()
}
