package aoc.day07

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

class Day07Test {
    private val partOne = day07.parts[0]
    private val partTwo = day07.parts[1]

    private fun expectShovel(answer: String, vararg instructions: String) =
        partOne.expect(instructions.joinToString("\n"), answer)

    private fun expectError(kind: ErrorKind, vararg instructions: String) =
        partOne.expectError(instructions.joinToString("\n"), kind)

    @Test
    fun examples() {
        partOne.expect(Data.example(7), "10185,13797")
        partTwo.expectError(Data.example(7), ErrorKind.NO_ANSWER)
        partOne.expect(Data.example(7, 2), "9,5")
        partTwo.expect(Data.example(7, 2), "10,7")
    }

    @Test
    fun instructionsAlsoWorkBackwards() {
        expectShovel("4,6", "A is +1,-2 from SHOVEL", "A is at 5,4")
        expectShovel("9,-4", "M is between A and SHOVEL", "M is at 5,-2", "A is at 1,0")
    }

    @Test
    fun cyclesAreSolvedTogether() {
        expectShovel("1,2", "SHOVEL is between O and B", "B is between SHOVEL and C", "O is at 0,0", "C is at 3,6")
        expectShovel("2,4", "SHOVEL is between A and B", "A is +2,+2 from SHOVEL", "B is at 0,2")
        // The same cycle, but in thirds.
        expectError(
            ErrorKind.NO_ANSWER,
            "SHOVEL is between O and B",
            "B is between SHOVEL and C",
            "O is at 0,0",
            "C is at 1,0",
        )
    }

    @Test
    fun aLocationCanAppearTwiceInAnInstruction() {
        expectShovel("3,4", "SHOVEL is between A and A", "A is at 3,4")
        expectShovel("3,4", "SHOVEL is between SHOVEL and A", "A is at 3,4")
        expectShovel("3,4", "SHOVEL is +0,-0 from SHOVEL", "SHOVEL is at 3,4")
        expectError(ErrorKind.NO_ANSWER, "SHOVEL is between SHOVEL and SHOVEL")
        expectError(ErrorKind.MALFORMED, "SHOVEL is at 3,4", "A is +0,+1 from A")
    }

    @Test
    fun halvesAreExactOnTheWayButNoAnswer() {
        val half = arrayOf("O is at 0,0", "A is at 1,3", "H is between O and A")
        expectShovel("2,-1", *half, "B is +3,-5 from H", "SHOVEL is between H and B")
        expectError(ErrorKind.NO_ANSWER, *half, "SHOVEL is +0,+0 from H")
    }

    @Test
    fun locationsThatAreNotDeterminedHaveNoAnswer() {
        for (input in listOf("", " \n\n", "A is at 1,2", "SHOVELS is at 1,2\nXX is at 1,2")) {
            day07.expectError(input, ErrorKind.NO_ANSWER)
        }
        expectError(ErrorKind.NO_ANSWER, "SHOVEL is +1,+1 from A")
        expectError(ErrorKind.NO_ANSWER, "A is +1,+1 from SHOVEL")
        expectError(ErrorKind.NO_ANSWER, "SHOVEL is between A and B", "A is at 1,1")
        expectError(ErrorKind.NO_ANSWER, "SHOVEL is +1,+1 from A", "A is -1,-1 from SHOVEL", "B is at 0,0")
    }

    @Test
    fun repeatedInstructionsMustAgree() {
        expectShovel("1,2", "SHOVEL is at 1,2", "SHOVEL is at 1,2", "SHOVEL is +1,+1 from A", "A is at 0,1")
        expectError(ErrorKind.MALFORMED, "SHOVEL is at 1,2", "SHOVEL is at 1,3")
        expectError(ErrorKind.MALFORMED, "SHOVEL is at 1,2", "SHOVEL is at 2,2")
        // Far from the target, and among locations that are not determined themselves.
        expectError(ErrorKind.MALFORMED, "SHOVEL is at 1,2", "A is +1,+1 from B", "B is +1,+1 from A")
        // Halfway is exact: it is not rounded to a whole coordinate.
        expectError(ErrorKind.MALFORMED, "SHOVEL is between A and B", "A is at 0,0", "B is at 1,0", "SHOVEL is at 0,0")
    }

    @Test
    fun anyWhitespaceAndSignsAreRead() =
        day07.expect("\r\n X is\tat +7,-0\r\n\r\n  SHOVEL is -0,+0   from X \r\n", "7,0")

    @Test
    fun otherLinesAreMalformed() {
        val lines = listOf(
            "A", "A is", "A is at", "A is at 1", "A is at 1,2,3", "A is at 1, 2", "A is at ,", "A is at 1,x",
            "A is at 1,2 from B", "A at 1,2", "A is 1,2 B", "A is 1,2 of B", "A is between B", "A is between B and",
            "A is between B or C", "a is at 1,2", "A is 1,2 from b", "A is between B and C1", "É is at 1,2",
            "A is at 9223372036854775808,0", "A is at 1.5,0",
        )
        for (line in lines) day07.expectError(line, ErrorKind.MALFORMED)
    }

    @Test
    fun bothEndsOfLongAreCoordinates() {
        val corner = "${Long.MIN_VALUE},${Long.MAX_VALUE}"
        expectShovel(corner, "SHOVEL is at $corner")
        expectShovel(corner, "A is at $corner", "SHOVEL is +0,+0 from A")
        expectShovel(corner, "SHOVEL is at $corner", "A is at $corner")
        // Twice the half: only the factors of the product are beyond Long.
        expectShovel(
            "4611686018427387903,0",
            "D is between A and SHOVEL",
            "A is at 4611686018427387902,0",
            "SHOVEL is +1,+0 from A",
        )
        // Here the smallest Long has to change its sign on the way.
        expectError(ErrorKind.UNSUPPORTED, "A is at $corner", "A is +0,+0 from SHOVEL")
    }

    @Test
    fun valuesBeyondLongAreUnsupported() {
        expectError(ErrorKind.UNSUPPORTED, "A is at ${Long.MAX_VALUE},0", "SHOVEL is +1,+0 from A")
        expectError(ErrorKind.UNSUPPORTED, "A is at 0,${Long.MIN_VALUE}", "SHOVEL is +0,-1 from A")
        val origin = "O is at 0,0"
        val doubling = List(70) { "${name(it)} is between O and ${name(it + 1)}" }
        val halving = List(70) { "${name(it + 1)} is between O and ${name(it)}" }
        for (chain in listOf(doubling, halving)) {
            expectError(ErrorKind.UNSUPPORTED, origin, "${name(0)} is at 1,1", *chain.toTypedArray())
        }
    }

    @Test
    fun longChainsAreFastAndNeedNoDeepStack() {
        val length = 20_000
        // Every instruction but the last refers to a location solved after it.
        val offsets = List(length) { "${name(it)} is +1,-1 from ${name(it + 1)}" }
        val chain = listOf("SHOVEL is +0,+0 from ${name(0)}") + offsets
        val end = "${name(length)} is at 0,0"
        partOne.expect((chain + end).joinToString("\n"), "$length,-$length", naiveMayRefuse = true)
        val shuffled = (chain + end).shuffled(Random(7))
        partOne.expect(shuffled.joinToString("\n"), "$length,-$length", naiveMayRefuse = true)
        // Walking the chain again for every one of these would be quadratic.
        val ends = List(length) { "${name(0)} is +$length,-$length from ${name(length)}" }
        partOne.expect((chain + ends + end).joinToString("\n"), "$length,-$length", naiveMayRefuse = true)
    }

    /** All locations have a true place, in halves; now and then an instruction is false. */
    @Test
    fun versionsAgreeOnRandomInstructions() {
        val random = Random(7)
        val names = listOf("SHOVEL", "X", "A", "B", "C", "D", "E", "F")
        val answers = IntArray(2)
        repeat(3_000) {
            val places = names.associateWith { random.nextInt(-4, 5) to random.nextInt(-4, 5) }
            val truths = truths(places)
            val instructions = MutableList(random.nextInt(4, 16)) { truths.random(random).random(random) }
            val hasLie = random.nextInt(4) == 0
            if (hasLie) instructions += "${names.random(random)} is +1,+0 from ${names.random(random)}"
            val input = instructions.shuffled(random).joinToString("\n")
            for ((index, part) in day07.parts.withIndex()) {
                part.expectAgreement(input)
                val outcome = part.reference.outcome(input)
                if (hasLie || outcome !is Outcome.Answer) continue
                val (x, y) = places.getValue(names[index])
                assertEquals("${x / 2},${y / 2}", outcome.text, input)
                assertTrue(x % 2 == 0 && y % 2 == 0, input)
                answers[index]++
            }
        }
        assertTrue(answers.all { it > 100 }, "too few inputs have an answer: ${answers.toList()}")
    }

    /** Every true instruction of each of the three forms. */
    private fun truths(places: Map<String, Pair<Int, Int>>): List<List<String>> {
        fun isWhole(x: Int, y: Int) = x % 2 == 0 && y % 2 == 0
        val placements = mutableListOf<String>()
        val offsets = mutableListOf<String>()
        val midpoints = mutableListOf<String>()
        for ((a, placeA) in places) {
            val (ax, ay) = placeA
            if (isWhole(ax, ay)) placements += "$a is at ${ax / 2},${ay / 2}"
            for ((b, placeB) in places) {
                val (bx, by) = placeB
                if (isWhole(ax - bx, ay - by)) offsets += "$a is ${(ax - bx) / 2},${(ay - by) / 2} from $b"
                for ((c, placeC) in places) {
                    if (placeB == placeC && b != c) continue
                    val isBetween = 2 * ax == bx + placeC.first && 2 * ay == by + placeC.second
                    if (isBetween) midpoints += "$a is between $b and $c"
                }
            }
        }
        return listOf(placements, offsets, midpoints).filter { it.isNotEmpty() }
    }

    /** Four letters for every number below 26⁴, never a target. */
    private fun name(number: Int): String =
        CharArray(4) { 'A' + number / listOf(17_576, 676, 26, 1)[it] % 26 }.concatToString()

    @Test
    fun acceptedAnswers() = day07.expectAcceptedAnswers()
}
