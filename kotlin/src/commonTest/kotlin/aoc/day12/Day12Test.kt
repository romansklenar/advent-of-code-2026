package aoc.day12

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
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class Day12Test {
    private val partOne = day12.parts[0]

    /** Part one with fewer expansions, so that the naive version can draw the map. */
    private fun partOneAfter(expansions: Int) = Part(
        naive = { fewestStepsOnTheMap(it, expansions) },
        reference = { fewestSteps(it, expansions) },
        best = { fewestStepsByQueue(it, expansions) },
    )

    private fun room(name: Char, recursive: List<String>, mundane: List<String>) =
        "Room \"$name\":\n\n${recursive.joinToString("\n")}\n\n${mundane.joinToString("\n")}\n\n"

    /** Room T with a mundane form that is easy to vary, and only itself inside. */
    private fun workshop(vararg mundane: String) = room('T', List(3) { "TTT" }, mundane.toList())

    /** A straight way from west to east in the middle row, closed rooms above and below: side^(expansions + 2) - 1. */
    private fun corridor(side: Int): String {
        val middle = side / 2
        val floor = List(side) { if (it == middle) ".".repeat(side) else "#".repeat(side) }
        val plan = List(side) { (if (it == middle) "T" else "x").repeat(side) }
        return room('T', plan, floor) + room('x', List(side) { "x".repeat(side) }, List(side) { "#".repeat(side) })
    }

    @Test
    fun example() {
        partOne.expect(Data.example(12), 19_472_200, naiveMayRefuse = true)
        partOneAfter(0).expect(Data.example(12), 40)
        for (expansions in 1..2) partOneAfter(expansions).expectAgreement(Data.example(12))
    }

    @Test
    fun realInputWithoutExpansions() {
        // Not expectAgreement, whose message would show the input.
        val outcomes = partOneAfter(0).outcomes(Data.input(12) ?: return)
        assertTrue(outcomes.size == 3 && outcomes.values.distinct().size == 1, "the versions disagree")
    }

    @Test
    fun aWorkshopOfOneSpaceTakesNoSteps() = partOne.expect(room('T', listOf("T"), listOf(".")), 0)

    @Test
    fun aStraightWay() {
        for ((expansions, steps) in listOf(8, 26, 80).withIndex()) partOneAfter(expansions).expect(corridor(3), steps)
        partOne.expect(corridor(3), 59_048, naiveMayRefuse = true)
    }

    @Test
    fun noWayAcross() {
        partOneAfter(0).expectError(workshop("#.#", ".#.", "#.#"), ErrorKind.NO_ANSWER)
        partOneAfter(1).expectError(workshop("###", "..#", "###"), ErrorKind.NO_ANSWER)
        partOne.expectError(workshop("###", "###", "###"), ErrorKind.NO_ANSWER, naiveMayRefuse = true)
        partOne.expectError(room('T', listOf("T"), listOf("#")), ErrorKind.NO_ANSWER)
    }

    @Test
    fun openingsOffTheMiddleMayOnlyBeDeadEnds() {
        // The north-east corner opens to two sides; the naive version does not mind.
        val corner = workshop("#..", "...", "#.#")
        assertEquals(8, fewestStepsOnTheMap(corner, 0))
        for (expansions in listOf(0, 8)) {
            Part(reference = { fewestSteps(it, expansions) }, best = { fewestStepsByQueue(it, expansions) })
                .expectError(corner, ErrorKind.UNSUPPORTED)
        }
        // An opening that leads to the middle doors, but to no other opening off the middle.
        val beside = corridor(5).replaceFirst("#####\n#####\n.....", "#.###\n#...#\n.....")
        partOneAfter(0).run { listOf(reference, best) }.forEach { version ->
            assertEquals(Outcome.Failure(ErrorKind.UNSUPPORTED), version?.outcome(beside))
        }
        val deadEnd = corridor(5).replaceFirst("#####", "#.###")
        partOneAfter(0).expect(deadEnd, 24)
        partOneAfter(1).expect(deadEnd, 124)
        // A room with a side entrance that the workshop does not contain.
        val unused = room('u', List(3) { "uuu" }, List(3) { "..." })
        partOneAfter(0).expect(corridor(3) + unused, 8)
    }

    @Test
    fun stepsBeyondLongAreUnsupported() {
        partOne.expect(corridor(77), 7_326_680_472_586_200_648, naiveMayRefuse = true)
        partOne.expectError(corridor(79), ErrorKind.UNSUPPORTED)
        partOne.expectError(corridor(101), ErrorKind.UNSUPPORTED)
    }

    /** The straight way fits a Long; a winding dead end beside its last room does not. */
    @Test
    fun aDetourBeyondLongDoesNotMatter() {
        val side = 77
        val middle = side / 2
        fun square(cell: (row: Int, column: Int) -> Char) =
            List(side) { row -> List(side) { column -> cell(row, column) }.joinToString("") }

        val cross = square { row, column -> if (row == middle || column == middle) '.' else '#' }
        val plan = square { row, column ->
            when {
                row == middle || column == middle -> 'T'
                row == middle - 1 && column == side - 1 -> 'w'
                else -> 'x'
            }
        }
        val winding = square { row, column ->
            val isOpen = when {
                row == 0 || row == side - 1 -> column == middle
                row % 2 == 1 -> column in 1..side - 2
                else -> column == if (row % 4 == 2) side - 2 else 1
            }
            if (isOpen) '.' else '#'
        }
        val upwards = square { _, column -> if (column == middle) 'w' else 'x' }
        val closed = room('x', List(side) { "x".repeat(side) }, List(side) { "#".repeat(side) })
        val input = room('T', plan, cross) + room('w', upwards, winding) + closed
        partOne.expect(input, 7_326_680_472_586_200_648, naiveMayRefuse = true)
    }

    @Test
    fun blankLinesAndSpaceAroundLinesDoNotMatter() {
        val corridor = corridor(3)
        partOneAfter(0).expect(corridor.replace("\n", " \r\n\t"), 8)
        partOneAfter(0).expect("\n\n" + corridor.replace("\n\n", "\n"), 8)
    }

    @Test
    fun emptyInputHasNoAnswer() {
        for (input in listOf("", " \n\r\n")) partOne.expectError(input, ErrorKind.NO_ANSWER)
    }

    @Test
    fun malformed() {
        val floor = listOf("#.#", "...", "#.#")
        val valid = workshop("#.#", "...", "#.#")
        val inputs = mapOf(
            "no room T" to room('t', List(3) { "ttt" }, floor),
            "text before the first room" to "x\n$valid",
            "a title without a colon" to valid.replace(":", ""),
            "a title with a longer name" to valid.replace("\"T\"", "\"TT\""),
            "a title without a name" to valid.replace("\"T\"", "\"\""),
            "a title with another letter than of ASCII" to valid.replace('T', 'é') + valid,
            "a title alone" to "Room \"T\":",
            "a room twice" to valid + valid,
            "an unknown room" to room('T', listOf("TTT", "TtT", "TTT"), floor),
            "neither wall nor space" to workshop("#.#", ".x.", "#.#"),
            "a missing row" to workshop("#.#", "..."),
            "one row too many" to workshop("#.#", "...", "#.#", "#.#"),
            "a short row" to workshop("#.#", "..", "#.#"),
            "one diagram only" to room('T', List(3) { "TTT" }, emptyList()),
            "an even side" to room('T', List(2) { "TT" }, List(2) { ".." }),
            "rooms of two sizes" to valid + corridor(5).replace('T', 'y').replace('x', 'z'),
        )
        for ((name, input) in inputs) {
            for (version in partOne.versions) {
                assertEquals(Outcome.Failure(ErrorKind.MALFORMED), version.outcome(input), "${version.name}: $name")
            }
        }
    }

    @Test
    fun versionsAgreeOnRandomSchematics() {
        val random = Random(12)
        var answers = 0
        var blocked = 0
        var refused = 0
        repeat(1_500) {
            // Only a side of 5 has room for a loop inside a block, where the way through fewer rooms can be the longer one.
            val side = if (random.nextBoolean()) 5 else 3
            val input = randomSchematic(random, side)
            val expansions = random.nextInt(if (side == 5) 2 else 3)
            val part = partOneAfter(expansions)
            // The naive version walks through side entrances too, so a refusal is not compared with it.
            when (part.reference.outcome(input)) {
                Outcome.Failure(ErrorKind.UNSUPPORTED) -> {
                    refused++
                    assertEquals(Outcome.Failure(ErrorKind.UNSUPPORTED), part.best?.outcome(input))
                }

                is Outcome.Answer -> {
                    answers++
                    part.expectAgreement(input)
                }

                else -> {
                    blocked++
                    part.expectAgreement(input)
                }
            }
        }
        val counts = "$answers answers, $blocked blocked, $refused refused"
        assertTrue(answers > 200 && blocked > 200 && refused > 50, counts)
    }

    /** Doors in the middle of every side, few openings elsewhere, and mostly closed rooms along the borders. */
    private fun randomSchematic(random: Random, side: Int): String {
        val names = "Tabc"
        val hasSideEntrances = random.nextInt(4) == 0
        val innerWallsInTen = random.nextInt(6)
        fun square(cell: (isBorder: Boolean, isMiddle: Boolean) -> Char) = List(side) { row ->
            List(side) { column ->
                val isBorder = row == 0 || column == 0 || row == side - 1 || column == side - 1
                cell(isBorder, row == side / 2 || column == side / 2)
            }.joinToString("")
        }
        val rooms = names.map { name ->
            val plan = square { isBorder, isMiddle ->
                if (isBorder && !isMiddle && !hasSideEntrances) 'x' else names.random(random)
            }
            val floor = square { isBorder, isMiddle ->
                val wallsInTen = when {
                    isMiddle -> 1
                    isBorder -> 10
                    else -> innerWallsInTen
                }
                if (random.nextInt(10) < wallsInTen) '#' else '.'
            }
            room(name, plan, floor)
        }
        return rooms.joinToString("") + room('x', List(side) { "x".repeat(side) }, List(side) { "#".repeat(side) })
    }

    @Test
    fun theHeapGivesTheFewestStepsFirst() {
        val random = Random(2)
        val heap = DoorHeap()
        val steps = List(500) { random.nextLong(100) }
        steps.forEachIndexed { door, number -> heap.push(Reached(door, number)) }
        assertEquals(steps.sorted(), generateSequence { heap.pop() }.map { it.steps }.toList())
        assertEquals(null, heap.pop())
    }

    @Test
    fun acceptedAnswers() = day12.expectAcceptedAnswers()
}
