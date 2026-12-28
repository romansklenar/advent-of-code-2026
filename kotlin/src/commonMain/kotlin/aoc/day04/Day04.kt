package aoc.day04

import aoc.Day
import aoc.Part
import aoc.noAnswer
import aoc.requireOnly

val day04 = Day(
    4,
    Part(naive = ::partOneNaive, reference = ::partOne),
    Part(naive = ::partTwoNaive, reference = ::partTwo, example = 2),
)

private const val ILLEGIBLE = '?'
private const val SYMBOLS = "roygbv$ILLEGIBLE"

fun partOneNaive(input: String): Int = barcodes(input).sumOf { fewestInstructions(it, ::printsCorrectly) }

fun partTwoNaive(input: String): Int = fewestInstructions(joinedBarcode(input), ::printsCorrectly)

fun partOne(input: String): Int = barcodes(input).sumOf { fewestInstructions(it, ::isConsistent) }

fun partTwo(input: String): Int = fewestInstructions(joinedBarcode(input), ::isConsistent)

/** The first number of instructions that suffices. One per position always does, and at times nothing less. */
private inline fun fewestInstructions(barcode: String, suffices: (String, Int) -> Boolean): Int =
    (1..barcode.length).first { suffices(barcode, it) }

/** Writes the best list of [count] instructions, prints it and compares the print with the barcode. */
private fun printsCorrectly(barcode: String, count: Int): Boolean {
    val instructions = List(count) { first ->
        (first..<barcode.length step count).map { barcode[it] }.find { it != ILLEGIBLE }
    }
    return barcode.indices.all { barcode[it] == ILLEGIBLE || barcode[it] == instructions[it % count] }
}

/** Whether each of [count] instructions prints a single colour, checked one instruction at a time. */
private fun isConsistent(barcode: String, count: Int): Boolean {
    for (first in 0..<count) {
        // Not the neighbour's colour: an illegible one matches both of two different colours.
        var firstLegible = ILLEGIBLE
        for (position in first..<barcode.length step count) {
            val colour = barcode[position]
            if (colour == ILLEGIBLE || colour == firstLegible) continue
            if (firstLegible != ILLEGIBLE) return false
            firstLegible = colour
        }
    }
    return true
}

/** One barcode per line, never an empty one. */
private fun barcodes(input: String): List<String> {
    // Not lineSequence(), which also ends a line at a lone \r.
    val barcodes = input.split('\n').map { line -> line.trim { it <= ' ' } }.filter { it.isNotEmpty() }
    barcodes.forEach { it.requireOnly(SYMBOLS) }
    return barcodes
}

private fun joinedBarcode(input: String): String =
    barcodes(input).joinToString("").ifEmpty { noAnswer("no barcode to print") }
