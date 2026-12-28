package aoc.day02

import aoc.Day
import aoc.Part
import aoc.malformed
import aoc.unsupported

val day02 = Day(
    2,
    Part(naive = ::partOneNaive, reference = ::partOne),
    Part(naive = ::partTwoNaive, reference = ::partTwo, example = 2),
)

/** The colours in the order in which the waypoints repeat them. A colour is its index here. */
private const val COLOURS = "roygbv"

/** The colour of the waypoint where the robot starts. */
private const val RED = 0

/** The distance to the next waypoint of the same colour, the longest move there is. */
private const val LAP = COLOURS.length

// Not isWhitespace(): every port skips just these and refuses the rest, such as a no-break space.
private const val WHITESPACE = " \t\n\r\u000C"

/** The naive part two goes through all the remaining instructions before every move. */
private const val NAIVE_LIMIT = 10_000

fun partOneNaive(input: String): Long = parse(input).fold(0L, ::walk)

fun partTwoNaive(input: String): Long {
    val remaining = parse(input).toMutableList()
    if (remaining.size > NAIVE_LIMIT) unsupported("more than $NAIVE_LIMIT instructions")
    var position = 0L
    while (remaining.isNotEmpty()) {
        val furthest = remaining.maxBy { walk(position, it) }
        remaining.remove(furthest)
        position = walk(position, furthest)
    }
    return position
}

fun partOne(input: String): Long = (listOf(RED) + parse(input)).zipWithNext(::distance).sum()

/**
 * The robot uses up red first, as nothing is further than a lap. The next furthest colour is always the one just
 * behind, so it goes on through violet, blue, green, yellow and orange, using up each, and never passes red again.
 * Every move is thus a lap less the colours it steps back, and those add up to the way from red back to the last
 * colour used.
 */
fun partTwo(input: String): Long {
    val program = parse(input)
    val laps = LAP.toLong() * program.size
    val last = program.filter { it != RED }.minOrNull() ?: return laps
    return laps - (LAP - last)
}

private fun parse(input: String): List<Int> = input.filterNot { it in WHITESPACE }.map { letter ->
    val colour = COLOURS.indexOf(letter)
    if (colour < 0) malformed("not a colour: $letter")
    colour
}

/** The position of the next waypoint of this colour, found by going from one waypoint to the next. */
private fun walk(from: Long, colour: Int): Long {
    var position = from + 1
    while (position % LAP != colour.toLong()) position++
    return position
}

private fun distance(from: Int, to: Int): Long = (to - from - 1).mod(LAP) + 1L
