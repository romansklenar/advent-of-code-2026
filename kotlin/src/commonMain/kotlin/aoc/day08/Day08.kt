package aoc.day08

import aoc.Day
import aoc.Part
import aoc.linesOfWords
import aoc.malformed
import aoc.noAnswer
import aoc.plusExact
import aoc.toNumber
import aoc.unsupported

val day08 = Day(
    8,
    Part(naive = ::partOneNaive, reference = ::partOne),
    Part(naive = ::partTwoNaive, reference = ::partTwo),
)

private const val PART_TWO_SHIFT = 100_000_000_000_000

/** The limits of most ports: the password is held in memory, and [lengthAfter] cannot overflow. */
private const val LONGEST_PASSWORD = 1L shl 20
private const val LAST_POSITION = 1L shl 60

/** Step 2^31 already writes beyond [LAST_POSITION]. */
private const val LAST_STEP = 1L shl 31

/** Beyond these the naive versions would build too long a string. */
private const val NAIVE_LIMIT_ONE = 1L shl 22
private const val NAIVE_LIMIT_TWO = 1L shl 47

/** The seed, and where in the extended string the password is; positions count from 1. */
private data class Parameters(val seed: String, val password: LongRange)

/** Extends the seed until it contains the password. */
fun partOneNaive(input: String): String {
    val (seed, password) = parse(input, shift = 0)
    if (password.last > NAIVE_LIMIT_ONE) unsupported("too long a string to build")
    return extend(seed, password.last).substring(password.first.toInt() - 1, password.last.toInt())
}

/**
 * Extends the seed only as far as the letters that were copied into the password. The steps that copied them are
 * found by going through all the lengths of the string.
 */
fun partTwoNaive(input: String): String {
    val (seed, password) = parse(input, PART_TWO_SHIFT)
    if (password.last > NAIVE_LIMIT_TWO) unsupported("too many steps to go through")
    var step = 0L
    var length = seed.length.toLong()
    val origins = password.map { position ->
        while (length < position) length += ++step
        // Copied in reverse, so letter `step` came last, the one after it second to last, and so on.
        step + (length - position)
    }
    val extended = extend(seed, 2 * step)
    return origins.joinToString("") { extended[it.toInt() - 1].toString() }
}

fun partOne(input: String): String = readPassword(parse(input, shift = 0))

fun partTwo(input: String): String = readPassword(parse(input, PART_TWO_SHIFT))

private fun readPassword(parameters: Parameters): String = buildString {
    for (position in parameters.password) append(letterAt(position, parameters.seed))
}

/** Follows the letter back from copy to original until it is one of the seed's. */
private fun letterAt(position: Long, seed: String): Char {
    var origin = position
    while (origin > seed.length) {
        val step = stepThatWrote(origin, seed)
        val offset = origin - lengthAfter(step - 1, seed)
        origin = 2 * step - offset
    }
    return seed[origin.toInt() - 1]
}

/** The first step after which the string reaches [position], which must lie behind the seed. */
private fun stepThatWrote(position: Long, seed: String): Long {
    var low = 1L
    var high = LAST_STEP
    while (low < high) {
        val middle = (low + high) / 2
        if (lengthAfter(middle, seed) >= position) high = middle else low = middle + 1
    }
    return low
}

private fun lengthAfter(step: Long, seed: String): Long = seed.length + step * (step + 1) / 2

/** The string after the first step that makes it at least [length] letters long. */
private fun extend(seed: String, length: Long): String {
    val extended = StringBuilder(seed)
    var step = 1
    while (extended.length < length) {
        extended.append(extended.substring(step - 1, 2 * step - 1).reversed())
        step++
    }
    return extended.toString()
}

/** The three `label: value` lines, in any order, with [shift] added to the start of the password. */
private fun parse(input: String, shift: Long): Parameters {
    val lines = input.linesOfWords
    val values = lines.associate { it.dropLast(1).joinToString(" ") to it.last() }
    // Three lines with these three labels: so none is repeated or unknown.
    if (lines.size != 3) malformed("not three lines")
    val seed = values["Seed:"] ?: malformed("no seed")
    val start = values["Password start:"]?.toNumber() ?: malformed("no password start")
    val length = values["Password length:"]?.toNumber() ?: malformed("no password length")
    if (!seed.all { it in 'a'..'z' || it in 'A'..'Z' }) malformed("a seed of more than letters")
    if (start < 1 || length < 0) malformed("a password outside the string")

    if (length == 0L) return Parameters(seed, LongRange.EMPTY)
    val first = start plusExact shift
    val last = first plusExact (length - 1)
    if (length > LONGEST_PASSWORD || last > LAST_POSITION) unsupported("too long or too far a password")
    // Step 2 needs a third letter, which only a longer seed has by then.
    if (seed.length == 1 && last > 2) noAnswer("a seed of one letter never grows beyond two")
    return Parameters(seed, first..last)
}
