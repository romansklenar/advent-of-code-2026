package aoc.day11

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
import kotlin.test.assertTrue

class Day11Test {
    private val partOne = day11.parts[0]
    private val partTwo = day11.parts[1]

    @Test
    fun example() {
        partOne.expect(Data.example(11), 3545)
        partTwo.expect(Data.example(11), 40)
    }

    @Test
    fun anEmptyProgramChangesNothing() {
        for (input in listOf("", " \r\n\n")) {
            partOne.expect(input, 2026)
            partTwo.expect(input, 1)
        }
    }

    @Test
    fun conditionsAreStrict() {
        partOne.expect("acc = acc + 1 if acc < 2026", 2026)
        partOne.expect("acc = acc + 1 if acc < 2027", 2027)
        partOne.expect("acc = acc + 1 if acc > 2026", 2026)
        partOne.expect("acc = acc + 1 if acc > 2025", 2027)
    }

    @Test
    fun oneInstructionHasAtMostTwoStarts() {
        partTwo.expect("acc = 5 - acc", 1)
        // 2026 stays, and 2025 moves onto it.
        partTwo.expect("acc = acc + 1 if acc < 2026", 2)
        // 2026 moves away, and 2025 moves onto it or stays.
        partTwo.expect("acc = acc + 1 if acc < 2027", 1)
        partTwo.expect("acc = acc + 1 if acc > 2025", 0)
        partTwo.expect("acc = 0 - acc if acc < 0", 2)
        partTwo.expect("acc = 0 - acc if acc > 0", 0)
    }

    @Test
    fun everyFoldDoublesTheStarts() {
        partTwo.expect(folds(3), 8)
        partTwo.expect(folds(10), 1 shl 10)
        // Too many separate ranges for the naive version.
        partTwo.expect(folds(20), 1 shl 20, naiveMayRefuse = true)
    }

    /** Each fold takes the absolute value and subtracts more than all the later ones together. */
    private fun folds(count: Int): String = generateSequence(5_000L) { it * 3 }.take(count).toList().reversed()
        .joinToString("\n") { "acc = 0 - acc if acc < 0\nacc = acc + -$it" }

    @Test
    fun blankLinesAndSpacingDoNotMatter() {
        val input = "\r\n  acc =\tacc  + 4 if acc < 2030 \r\n\r\nacc = 4056 - acc"
        partOne.expect(input, 2026)
        partTwo.expect(input, 2)
    }

    @Test
    fun numbersMayHaveASign() {
        partOne.expect("acc = acc + +5 if acc > +2025", 2031)
        partOne.expect("acc = -5 - acc if acc > -1", -2031)
        for (number in listOf("+-5", "--5", "-", "+", "- 5")) {
            day11.expectError("acc = acc + $number", ErrorKind.MALFORMED)
        }
    }

    @Test
    fun otherLinesAreMalformed() {
        val lines = listOf(
            "acc",
            "acc = 5",
            "acc=acc+5",
            "acc = acc - 5",
            "acc = acc - acc",
            "acc = 5 + acc",
            "acc = acc * 5",
            "abc = acc + 5",
            "acc : acc + 5",
            "acc = acc + 5 if",
            "acc = acc + 5 if acc = 5",
            "acc = acc + 5 if acc <= 5",
            "acc = acc + 5 if 5 < acc",
            "acc = acc + 5 if abc < 5",
            "acc = acc + 5 or acc < 5",
            "acc = acc + 5 if acc < 5 5",
            "acc = acc + x",
            "acc = acc + 5 if acc < x",
            "acc = acc + 9223372036854775808",
            "acc = acc + 5 if acc > -9223372036854775809",
        )
        // Malformed also behind an instruction that overflows.
        for (line in lines) day11.expectError("acc = acc + ${Long.MAX_VALUE}\n$line", ErrorKind.MALFORMED)
    }

    @Test
    fun partOneReachesBothEndsOfLongButNotBeyond() {
        partOne.expect("acc = acc + ${Long.MAX_VALUE - 2026}", Long.MAX_VALUE)
        partOne.expectError("acc = acc + ${Long.MAX_VALUE - 2025}", ErrorKind.UNSUPPORTED)
        partOne.expect("acc = acc + ${Long.MIN_VALUE}", Long.MIN_VALUE + 2026)
        partOne.expect("acc = ${Long.MIN_VALUE + 2026} - acc", Long.MIN_VALUE)
        partOne.expectError("acc = ${Long.MIN_VALUE + 2025} - acc", ErrorKind.UNSUPPORTED)
        // -1 - acc turns the smallest value into the largest; 0 - acc has no result for it.
        val smallest = "acc = ${Long.MIN_VALUE + 2026} - acc\n"
        partOne.expect(smallest + "acc = -1 - acc", Long.MAX_VALUE)
        partOne.expectError(smallest + "acc = 0 - acc", ErrorKind.UNSUPPORTED)
        // An overflow on the way counts, although the next instruction would lead back.
        partOne.expectError("acc = acc + ${Long.MAX_VALUE}\nacc = acc + -5000", ErrorKind.UNSUPPORTED)
        // An instruction that does not run cannot overflow.
        partOne.expect("acc = acc + ${Long.MAX_VALUE} if acc < 2026", 2026)
    }

    @Test
    fun partTwoRefusesMoreStartsWithinReachThanALongCanCount() {
        val most = Long.MAX_VALUE / 2 - 2026
        for (program in listOf("acc = acc + $most", "acc = acc + -$most", "acc = $most - acc", "acc = -$most - acc")) {
            partTwo.expect(program, 1)
            partTwo.expectError("$program\nacc = acc + 1", ErrorKind.UNSUPPORTED)
        }
        partTwo.expect("acc = 0 - acc if acc < 0\nacc = acc + -$most", 2)
        for (x in listOf(Long.MIN_VALUE, Long.MIN_VALUE + 1, Long.MAX_VALUE)) {
            partTwo.expectError("acc = acc + $x", ErrorKind.UNSUPPORTED)
            partTwo.expectError("acc = $x - acc if acc < 0", ErrorKind.UNSUPPORTED)
        }
    }

    @Test
    fun conditionsAtTheEndsOfLong() {
        // The first two never hold, the others hold for every start that matters.
        for (condition in listOf("< ${Long.MIN_VALUE}", "> ${Long.MAX_VALUE}")) {
            partOne.expect("acc = acc + 7 if acc $condition", 2026)
            partTwo.expect("acc = 7 - acc if acc $condition", 1)
        }
        for (condition in listOf("> ${Long.MIN_VALUE}", "< ${Long.MAX_VALUE}", "> ${Long.MIN_VALUE + 1}")) {
            partOne.expect("acc = acc + 7 if acc $condition", 2033)
            partTwo.expect("acc = 7 - acc if acc $condition", 1)
        }
    }

    /** Part one can run a program from any start: an addition in front of it turns 2026 into that start. */
    @Test
    fun versionsAgreeWithRunningEveryStart() {
        val random = Random(11)
        val counts = mutableSetOf<Int>()
        repeat(300) {
            // The accumulator stays near 2026 and -2026, so that is where the conditions must be.
            val program = List(random.nextInt(9)) {
                randomInstruction(random, x = random.nextLong(-20, 21), y = 2026 + random.nextLong(-40, 41))
            }.joinToString("\n")
            val distances = 2026 - 8 * 20..2026 + 8 * 20
            val count = (distances + distances.map { -it }).count { start ->
                partOne.reference.outcome("acc = acc + ${start - 2026}\n$program") == Outcome.Answer("2026")
            }
            partTwo.expect(program, count)
            counts += count
        }
        assertTrue(counts.containsAll(listOf(0, 1, 2, 3)), "too uniform: $counts")
    }

    @Test
    fun versionsAgreeOnRandomPrograms() {
        val random = Random(2026)
        val kinds = mutableSetOf<Boolean>()
        repeat(1_000) {
            // From small numbers up to sums beyond Long.
            val largest = 5_000L shl random.nextInt(48)
            val program = List(random.nextInt(16)) {
                randomInstruction(random, x = random.nextLong(-largest, largest), y = random.nextLong(largest))
            }.joinToString("\n")
            partTwo.expectAgreement(program)
            kinds += partTwo.reference.outcome(program) is Outcome.Answer
        }
        assertEquals(setOf(true, false), kinds)
    }

    private fun randomInstruction(random: Random, x: Long, y: Long): String {
        val change = if (random.nextBoolean()) "acc + $x" else "$x - acc"
        val limit = if (random.nextBoolean()) y else -y
        val condition = listOf("", " if acc < $limit", " if acc > $limit").random(random)
        return "acc = $change$condition"
    }

    @Test
    fun acceptedAnswers() = day11.expectAcceptedAnswers()
}
