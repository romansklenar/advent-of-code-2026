package aoc.day05

import aoc.AocException
import aoc.Day
import aoc.Part
import aoc.malformed
import aoc.plusExact
import aoc.timesExact
import aoc.toNumber
import aoc.unsupported
import aoc.words

val day05 = Day(
    5,
    Part(naive = ::partOneNaive, reference = ::partOne),
    Part(naive = ::partTwoNaive, reference = ::partTwo),
)

private const val PRESSES = 3

/** The largest number on the four digits of part two. */
private const val LARGEST_SHOWN = 9_999L

/** Part one refuses to collect more values than this, long before the memory is full. */
private const val MOST_VALUES = 1_000_000

/** The naive part one tries at most the cube of this many sequences. */
private const val NAIVE_LIMIT = 50

/** Digits stay text where they are appended, searched for or inserted, as leading zeros count there. */
private sealed interface Button {
    class Append(val digits: String) : Button

    class Multiply(val factor: Long) : Button

    class Divide(val divisor: Long) : Button

    class Replace(val old: String, val new: String) : Button

    data object Octal : Button

    data object Backspace : Button
}

/** Tries every sequence of three presses on the text of the display. */
fun partOneNaive(input: String): Long {
    val labels = labels(input)
    if (labels.size > NAIVE_LIMIT) unsupported("too many buttons to try every sequence")
    val reached = mutableSetOf("0")
    for (first in labels) {
        val one = pressText(first, "0")
        reached += one
        for (second in labels) {
            val two = pressText(second, one)
            reached += two
            for (third in labels) reached += pressText(third, two)
        }
    }
    return reached.map { it.toLong() }.checkedSum()
}

/** Presses every button on every known display, again and again until nothing new appears. */
fun partTwoNaive(input: String): Long {
    val labels = labels(input)
    val reached = mutableSetOf("0")
    do {
        val known = reached.toList()
        for (display in known) {
            for (label in labels) {
                val result = try {
                    pressText(label, display)
                } catch (_: AocException) {
                    continue // Beyond Long is beyond the display too.
                }
                if (result.length <= 4) reached += result
            }
        }
    } while (reached.size > known.size)
    return reached.sumOf { it.toLong() }
}

/** The labels without brackets, once the parser of the reference has accepted them. */
private fun labels(input: String): List<String> {
    parseButtons(input)
    return input.words.map { it.removeSurrounding("[", "]") }
}

private fun pressText(label: String, display: String): String {
    val text = when {
        label == "oct" -> display.toLong().toString(radix = 8)
        label == "bksp" -> display.dropLast(1)
        label.startsWith("*") -> (display.toLong() timesExact label.drop(1).toLong()).toString()
        label.startsWith("/") -> (display.toLong() / label.drop(1).toLong()).toString()
        "->" in label -> display.replace(label.substringBefore("->"), label.substringAfter("->"))
        else -> display + label
    }
    val result = text.trimStart('0').ifEmpty { "0" }
    if (result.toLongOrNull() == null) unsupported("a display beyond Long")
    return result
}

/** Presses every button on the values that were new after the press before. */
fun partOne(input: String): Long {
    val buttons = parseButtons(input)
    val reached = hashSetOf(0L)
    var newest = listOf(0L)
    repeat(PRESSES) {
        val next = mutableListOf<Long>()
        for (shown in newest) {
            for (button in buttons) {
                val result = button.press(shown, Long.MAX_VALUE) ?: unsupported("a display beyond Long")
                if (reached.add(result)) next += result
            }
            if (reached.size > MOST_VALUES) unsupported("more than $MOST_VALUES values")
        }
        newest = next
    }
    return reached.checkedSum()
}

/** Breadth-first search over the values of the display. */
fun partTwo(input: String): Long {
    val buttons = parseButtons(input)
    val isReached = BooleanArray(LARGEST_SHOWN.toInt() + 1)
    val queue = ArrayDeque<Long>()
    isReached[0] = true
    queue += 0
    var sum = 0L
    while (queue.isNotEmpty()) {
        val shown = queue.removeFirst()
        sum += shown
        for (button in buttons) {
            val result = button.press(shown, LARGEST_SHOWN) ?: continue
            if (isReached[result.toInt()]) continue
            isReached[result.toInt()] = true
            queue += result
        }
    }
    return sum
}

/** No value is negative, so whether the sum overflows does not depend on the order. */
private fun Iterable<Long>.checkedSum(): Long = fold(0L) { sum, value -> sum plusExact value }

/** What the display shows after the press, or null where that would be more than [largest]. */
private fun Button.press(shown: Long, largest: Long): Long? = when (this) {
    is Button.Append -> append(shown, digits, largest)
    is Button.Multiply -> if (factor > 0 && shown > largest / factor) null else shown * factor
    is Button.Divide -> shown / divisor
    is Button.Replace -> append(0, shown.toString().replace(old, new), largest)
    Button.Octal -> append(0, shown.toString(radix = 8), largest)
    Button.Backspace -> shown / 10
}

/** Types [digits] after the number [shown], or gives null once that is more than [largest]. */
private fun append(shown: Long, digits: String, largest: Long): Long? {
    var number = shown
    for (character in digits) {
        val digit = character.digitToInt()
        if (number > (largest - digit) / 10) return null
        number = number * 10 + digit
    }
    return number
}

private fun parseButtons(input: String): List<Button> = input.words.map { word ->
    val label = word.removeSurrounding("[", "]")
    when {
        label == word -> malformed("not a button: ${word.take(30)}")
        label == "oct" -> Button.Octal
        label == "bksp" -> Button.Backspace
        label.startsWith("*") -> Button.Multiply(label.drop(1).operand())
        label.startsWith("/") -> Button.Divide(label.drop(1).operand().also { if (it == 0L) malformed("[/0]") })
        "->" in label -> Button.Replace(label.substringBefore("->").digits(), label.substringAfter("->").digits())
        else -> Button.Append(label.digits())
    }
}

/** A number without a sign, which [toNumber] would accept. */
private fun String.operand(): Long =
    if (all { it in '0'..'9' }) toNumber() else malformed("not a run of digits: ${take(30)}")

/** The digits as they are, once checked like a number. */
private fun String.digits(): String = also { operand() }
