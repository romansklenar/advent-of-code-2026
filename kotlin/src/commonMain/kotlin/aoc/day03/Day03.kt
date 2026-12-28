package aoc.day03

import aoc.Day
import aoc.Part
import aoc.malformed
import aoc.noAnswer
import aoc.words
import kotlin.math.abs

val day03 = Day(
    3,
    Part(naive = ::partOneNaive, reference = ::partOne),
    Part(naive = ::partTwoNaive, reference = ::partTwo),
)

private const val TREE = '#'
private const val GROUND = '.'

private data class Position(val row: Int, val column: Int)

/** A diagonal of a square that is parallel to the map goes as far down as it goes sideways. */
fun partOneNaive(input: String): Long = countByDiagonals(input) { down, right -> abs(down) == abs(right) }

fun partTwoNaive(input: String): Long = countByDiagonals(input) { _, _ -> true }

fun partOne(input: String): Long = Forest(input).countSquares(maxDown = 0)

fun partTwo(input: String): Long = Forest(input).countSquares(maxDown = Int.MAX_VALUE)

/** Takes every two trees as opposite corners of a square, so it finds each square twice, once per diagonal. */
private fun countByDiagonals(input: String, isWanted: (down: Int, right: Int) -> Boolean): Long {
    val trees = parseMap(input).flatMapIndexed { row, cells ->
        cells.indices.filter { cells[it] == TREE }.map { Position(row, it) }
    }
    val forest = trees.toHashSet()
    var diagonals = 0L
    for ((index, from) in trees.withIndex()) {
        for (to in trees.subList(index + 1, trees.size)) {
            val down = to.row - from.row
            val right = to.column - from.column
            // With an odd sum the other two corners are not on cells.
            if ((down + right) % 2 != 0 || !isWanted(down, right)) continue
            // From one tree to the next corner, and the same way back from the other tree to the last corner.
            val sideDown = (down + right) / 2
            val sideRight = (right - down) / 2
            if (Position(from.row + sideDown, from.column + sideRight) in forest &&
                Position(to.row - sideDown, to.column - sideRight) in forest
            ) {
                diagonals++
            }
        }
    }
    return diagonals / 2
}

private class Forest(input: String) {
    private val rows = parseMap(input)

    /** The columns of the trees in each row, from left to right. */
    private val treeColumns = rows.map { row -> row.indices.filter { row[it] == TREE }.toIntArray() }

    /**
     * Each side of a square is the previous one turned by 90°, so exactly one of the four goes right and not up.
     * Every square is counted from that side only, which goes at most [maxDown] rows down. The turned side then goes
     * as far down as this one goes right, and as far left as this one goes down.
     */
    fun countSquares(maxDown: Int): Long {
        var squares = 0L
        for (row in rows.indices) {
            for (column in treeColumns[row]) {
                // Further down, the turned side would leave the map on the left, or this one at the bottom.
                for (down in 0..minOf(maxDown, column, rows.lastIndex - row)) {
                    val maxRight = rows.lastIndex - row - down
                    for (other in treeColumns[row + down]) {
                        val right = other - column
                        if (right <= 0) continue
                        if (right > maxRight) break
                        if (isTree(row + right, column - down) && isTree(row + down + right, other - down)) squares++
                    }
                }
            }
        }
        return squares
    }

    private fun isTree(row: Int, column: Int) = rows[row][column] == TREE
}

/** The rows of the map, all of the same length. */
private fun parseMap(input: String): List<String> {
    val rows = input.words
    if (rows.isEmpty()) noAnswer("no map")
    if (rows.any { it.length != rows[0].length }) malformed("rows of different lengths")
    if (rows.any { row -> row.any { it != TREE && it != GROUND } }) malformed("a cell that is neither tree nor ground")
    return rows
}
