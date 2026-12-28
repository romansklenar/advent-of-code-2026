package aoc.day01

import aoc.Day
import aoc.Part
import aoc.noAnswer
import aoc.timesExact
import aoc.toNumber
import aoc.words

val day01 = Day(
    1,
    Part(naive = ::partOneNaive, reference = ::partOne),
    Part(naive = ::partTwoNaive, reference = ::partTwo),
)

/** An ID and how many containers carry it. */
private data class Tally(val id: Long, val count: Int)

// The puzzle leaves equal counts open: the smaller ID ranks first, so the order does not depend on the hash map's.
private val mostCommonFirst = compareByDescending<Tally> { it.count }.thenBy { it.id }
private val leastCommonFirst = compareBy<Tally> { it.count }.thenBy { it.id }

fun partOneNaive(input: String): Long = tallyByScanning(input).sortedWith(mostCommonFirst).take(3).product()

fun partTwoNaive(input: String): Long = tallyByScanning(input).sortedWith(leastCommonFirst).take(3).product()

fun partOne(input: String): Long = tally(input).firstThree(mostCommonFirst).product()

fun partTwo(input: String): Long = tally(input).firstThree(leastCommonFirst).product()

/** Goes through the whole list again for every distinct ID. */
private fun tallyByScanning(input: String): List<Tally> {
    val ids = input.words.map { it.toNumber() }
    return ids.distinct().map { id -> Tally(id, ids.count { it == id }) }
}

private fun tally(input: String): List<Tally> =
    input.words.groupingBy { it.toNumber() }.eachCountTo(HashMap()).map { (id, count) -> Tally(id, count) }

/** The first three in the order of [ranking], in one pass instead of sorting them all. */
private fun List<Tally>.firstThree(ranking: Comparator<Tally>): List<Tally> {
    val best = mutableListOf<Tally>()
    for (tally in this) {
        if (best.size == 3 && ranking.compare(tally, best.last()) > 0) continue
        best += tally
        best.sortWith(ranking)
        if (best.size > 3) best.removeLast()
    }
    return best
}

private fun List<Tally>.product(): Long {
    if (size < 3) noAnswer("fewer than three distinct IDs")
    return fold(1L) { product, tally -> product timesExact tally.id }
}
