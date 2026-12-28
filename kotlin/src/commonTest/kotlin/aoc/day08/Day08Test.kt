package aoc.day08

import aoc.Data
import aoc.ErrorKind
import aoc.expect
import aoc.expectAcceptedAnswers
import aoc.expectAgreement
import aoc.expectError
import kotlin.random.Random
import kotlin.test.Test

private const val SHIFT = 100_000_000_000_000
private const val LAST_POSITION = 1L shl 60

class Day08Test {
    private val partOne = day08.parts[0]
    private val partTwo = day08.parts[1]

    private fun parameters(seed: String, start: Long, length: Long) =
        "Seed: $seed\nPassword start: $start\nPassword length: $length\n"

    @Test
    fun example() {
        partOne.expect(Data.example(8), "dceacbed")
        partTwo.expect(Data.example(8), "edebcaac")
    }

    @Test
    fun theFirstStepsOfTheExample() {
        partOne.expect(parameters("abcde", 1, 20), "abcdeacbedccaedebcae")
        partOne.expect(parameters("abcde", 2, 3), "bcd")
        // Two letters are enough: ab, then a, ab and baa.
        partOne.expect(parameters("ab", 1, 8), "abaabbaa")
    }

    @Test
    fun everyLetterOfAShortString() {
        for (seed in listOf("ab", "abc", "Zebra", "abcdefghijklmnopqrstuvwxyz")) {
            partOne.expectAgreement(parameters(seed, 1, 5_000))
        }
    }

    @Test
    fun farPasswordsAcrossTwoSteps() {
        val seed = "abcdefg"
        for (step in 14_142_140L..14_142_142L) {
            val lastOfStep = seed.length + step * (step + 1) / 2
            partTwo.expectAgreement(parameters(seed, lastOfStep - 2 - SHIFT, 5))
        }
    }

    @Test
    fun aSeedOfOneLetterGrowsToTwo() {
        partOne.expect(parameters("a", 1, 2), "aa")
        partOne.expect(parameters("a", 2, 1), "a")
        for ((start, length) in listOf(1L to 3L, 2L to 2L, 3L to 1L)) {
            partOne.expectError(parameters("a", start, length), ErrorKind.NO_ANSWER)
        }
        partTwo.expectError(parameters("a", 1, 1), ErrorKind.NO_ANSWER)
        // The limits come first.
        day08.expectError(parameters("a", LAST_POSITION, 2), ErrorKind.UNSUPPORTED)
    }

    @Test
    fun anEmptyPasswordIsEmptyWhereverItStarts() {
        for (seed in listOf("a", "abcde")) {
            for (start in listOf(1L, 60L, Long.MAX_VALUE)) day08.expect(parameters(seed, start, 0), "")
        }
    }

    @Test
    fun linesInAnyOrder() =
        partOne.expect("\r\nPassword length: 8\r\n\r\n  Seed:  abcde \r\nPassword start: +60", "dceacbed")

    @Test
    fun missingRepeatedOrUnknownLinesAreMalformed() {
        val seed = "Seed: abcde"
        val start = "Password start: 60"
        val length = "Password length: 8"
        val inputs = listOf(
            listOf(),
            listOf("\n \n"),
            listOf(start, length),
            listOf(seed, length),
            listOf(seed, start),
            listOf("Seed:", start, length),
            listOf(seed, start, start),
            listOf(seed, start, length, length),
            listOf(seed, start, length, "Password end: 67"),
            listOf(seed, start, "length: 8"),
            listOf("abcde", start, length),
        )
        for (lines in inputs) day08.expectError(lines.joinToString("\n"), ErrorKind.MALFORMED)
    }

    @Test
    fun aSeedHasOnlyTheLettersAToZ() {
        partOne.expect(parameters("aBcDe", 5, 5), "eacBe")
        // The last one starts with a Cyrillic letter that looks like an a.
        for (seed in listOf("abc1", "ab-c", "ab_c", "abč", "\u0430bc")) {
            day08.expectError(parameters(seed, 1, 1), ErrorKind.MALFORMED)
        }
    }

    @Test
    fun numbersOutsideTheStringAreMalformed() {
        for ((start, length) in listOf("0" to "8", "-1" to "8", "60" to "-1", "x" to "8", "60" to "8.0")) {
            val input = "Seed: abcde\nPassword start: $start\nPassword length: $length"
            day08.expectError(input, ErrorKind.MALFORMED)
        }
        day08.expectError("Seed: abcde\nPassword start: 9223372036854775808\nPassword length: 1", ErrorKind.MALFORMED)
    }

    @Test
    fun passwordsBeyondTheLimitsAreUnsupported() {
        partOne.expectAgreement(parameters("abcde", 1, 1L shl 20))
        day08.expectError(parameters("abcde", 1, (1L shl 20) + 1), ErrorKind.UNSUPPORTED)

        // The last eight letters within the limit, computed with Python's unbounded integers.
        val start = LAST_POSITION - 7
        partOne.expect(parameters("abcde", start, 8), "bedeaccd", naiveMayRefuse = true)
        partTwo.expect(parameters("abcde", start - SHIFT, 8), "bedeaccd", naiveMayRefuse = true)
        partOne.expectError(parameters("abcde", start, 9), ErrorKind.UNSUPPORTED)
        partTwo.expectError(parameters("abcde", start - SHIFT, 9), ErrorKind.UNSUPPORTED)
        // The end of the second one wraps around to an empty password when it is not checked.
        for ((first, length) in listOf(Long.MAX_VALUE to 1L, Long.MAX_VALUE to 2L, 1L to Long.MAX_VALUE)) {
            day08.expectError(parameters("abcde", first, length), ErrorKind.UNSUPPORTED)
        }
    }

    @Test
    fun versionsAgreeOnRandomPasswords() {
        val random = Random(8)
        repeat(500) {
            partOne.expectAgreement(parameters(random.seed(), random.nextLong(1, 5_000), random.nextLong(100)))
        }
        repeat(10) {
            partTwo.expectAgreement(parameters(random.seed(), random.nextLong(1, SHIFT / 4), random.nextLong(100)))
        }
    }

    @Test
    fun acceptedAnswers() = day08.expectAcceptedAnswers()

    private fun Random.seed(): String = List(nextInt(1, 12)) { 'a' + nextInt(26) }.joinToString("")
}
