package aoc.day11

import aoc.Day
import aoc.Part
import aoc.linesOfWords
import aoc.malformed
import aoc.minusExact
import aoc.plusExact
import aoc.toNumber
import aoc.unsupported

val day11 = Day(
    11,
    Part(reference = ::partOne),
    Part(naive = ::partTwoNaive, reference = ::partTwo),
)

/** The item number of the hard copy of pi. */
private const val ITEM = 2026L

/** The naive version stops at this many ranges, as every condition can double them. */
private const val NAIVE_LIMIT = 200_000

/** `acc = X - acc` if it [mirrors], else `acc = acc + X`; it always runs when there is no [condition]. */
private data class Instruction(val mirrors: Boolean, val x: Long, val condition: Condition?) {
    fun run(acc: Long): Long = if (mirrors) x minusExact acc else acc plusExact x
}

/** The values at which an instruction is [running], and all the others, at which it is [resting]. */
private data class Condition(val running: LongRange, val resting: LongRange)

fun partOne(input: String): Long = parse(input).fold(ITEM) { acc, instruction ->
    if (instruction.condition != null && acc in instruction.condition.resting) acc else instruction.run(acc)
}

/** Goes backwards through the program with the set of values that end at [ITEM], as ranges. */
fun partTwoNaive(input: String): Long {
    val program = parse(input)
    checkReach(program)
    val starts = program.foldRight(listOf(ITEM..ITEM)) { instruction, after ->
        if (after.size > NAIVE_LIMIT) unsupported("too many ranges of starts")
        val changed = after.map { instruction.undo(it) }
        val condition = instruction.condition ?: return@foldRight changed
        (changed.within(condition.running) + after.within(condition.resting)).merged()
    }
    return starts.sumOf { it.last - it.first + 1 }
}

/**
 * Goes forwards with the number of starts that reach each value of the accumulator. That number is a step function,
 * kept as its [Change]s in no particular order; the answer is its height at [ITEM].
 */
fun partTwo(input: String): Long {
    val program = parse(input)
    val reach = checkReach(program)
    val everyStartOnce = listOf(Change(-reach, 1), Change(reach + 1, -1))
    return program.fold(everyStartOnce) { changes, instruction -> changes.after(instruction) }
        .filter { it.from <= ITEM }
        .sumOf { it.by }
}

/** Each value from [from] upwards is reached by [by] more starts than the values below. */
private data class Change(val from: Long, val by: Long) {
    /** A mirror turns a rise just above `from - 1` into a drop just above that value's image. */
    fun moved(instruction: Instruction): Change =
        if (instruction.mirrors) Change(instruction.run(from - 1), -by) else Change(instruction.run(from), by)
}

private fun List<Change>.after(instruction: Instruction): List<Change> {
    val condition = instruction.condition ?: return map { it.moved(instruction) }
    val (running, resting) = partition { it.from in condition.running }
    // Outside its own side of the cut each part must be 0, so its changes must add up to 0. An unsorted sum may
    // wrap around on the way, but its result is a number of starts, which fits.
    val surplus = running.sumOf { it.by }
    // Nothing to make up for; a condition that never holds must stop here, as it may have no cut within Long.
    if (surplus == 0L) return resting + running.map { it.moved(instruction) }
    val cut = maxOf(condition.running.first, condition.resting.first)
    return resting + Change(cut, surplus) + (running + Change(cut, -surplus)).map { it.moved(instruction) }
}

/**
 * How far from 0 a start can be: an instruction changes the distance from 0 by at most |X|, so a start further away
 * than the sum of them all cannot come back to [ITEM]. Fails when the number of starts within reach does not fit a
 * `Long`; otherwise every value and every number of starts in part two fits, in either version.
 */
private fun checkReach(program: List<Instruction>): Long {
    val reach = program.fold(ITEM) { sum, (_, x) -> if (x < 0) sum minusExact x else sum plusExact x }
    if (reach > Long.MAX_VALUE / 2) unsupported("more starts than a Long can count")
    return reach
}

private fun Instruction.undo(after: LongRange): LongRange =
    if (mirrors) x - after.last..x - after.first else after.first - x..after.last - x

private fun List<LongRange>.within(limits: LongRange): List<LongRange> =
    map { maxOf(it.first, limits.first)..minOf(it.last, limits.last) }.filterNot { it.isEmpty() }

/** The same values in ascending order, with ranges that touch joined. The ranges must be disjoint. */
private fun List<LongRange>.merged(): List<LongRange> {
    val merged = mutableListOf<LongRange>()
    for (range in sortedBy { it.first }) {
        val previous = merged.lastOrNull()
        if (previous != null && previous.last + 1 == range.first) {
            merged[merged.lastIndex] = previous.first..range.last
        } else {
            merged += range
        }
    }
    return merged
}

private fun parse(input: String): List<Instruction> = input.linesOfWords.map { words ->
    if (words.size != 5 && words.size != 9) malformed("neither an instruction nor one with a condition")
    val (target, equals, left, operator, right) = words
    if (target != "acc" || equals != "=") malformed("not an assignment to acc")
    val condition = if (words.size == 9) parseCondition(words.drop(5)) else null
    when {
        left == "acc" && operator == "+" -> Instruction(mirrors = false, right.toNumber(), condition)
        operator == "-" && right == "acc" -> Instruction(mirrors = true, left.toNumber(), condition)
        else -> malformed("neither acc + X nor X - acc")
    }
}

private fun parseCondition(words: List<String>): Condition {
    val (keyword, register, comparison, limit) = words
    if (keyword != "if" || register != "acc") malformed("not a condition on acc")
    val y = limit.toNumber()
    return when (comparison) {
        "<" -> Condition(running = Long.MIN_VALUE..<y, resting = y..Long.MAX_VALUE)
        ">" -> Condition(running = above(y), resting = Long.MIN_VALUE..y)
        else -> malformed("neither < nor >")
    }
}

private fun above(y: Long): LongRange = if (y == Long.MAX_VALUE) LongRange.EMPTY else y + 1..Long.MAX_VALUE
