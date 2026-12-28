package aoc.day07

import aoc.Day
import aoc.Part
import aoc.linesOfWords
import aoc.malformed
import aoc.minusExact
import aoc.noAnswer
import aoc.plusExact
import aoc.timesExact
import aoc.toNumber
import aoc.unsupported
import kotlin.math.absoluteValue

// The puzzle has no example with an X; 07-2.txt is this repository's own.
val day07 = Day(
    7,
    Part(naive = ::partOneNaive, reference = ::partOne),
    Part(naive = ::partTwoNaive, reference = ::partTwo, example = 2),
)

private const val SHOVEL = "SHOVEL"
private const val BARREL = "X"

/** The naive version goes through every solved equation for each new one. */
private const val NAIVE_LIMIT = 2_000

fun partOneNaive(input: String): String = locateNaive(SHOVEL, input)

fun partTwoNaive(input: String): String = locateNaive(BARREL, input)

fun partOne(input: String): String = locate(SHOVEL, input)

fun partTwo(input: String): String = locate(BARREL, input)

/** Gauss-Jordan elimination: a newly solved location disappears from all the other equations at once. */
private fun locateNaive(target: String, input: String): String {
    val equations = parse(input)
    if (equations.size > NAIVE_LIMIT) unsupported("more than $NAIVE_LIMIT instructions")
    val solved = HashMap<String, Equation>()
    for (equation in equations) {
        for (name in equation.names.filter { it in solved }) equation.eliminate(name, solved.getValue(name))
        if (equation.saysNothingNew()) continue
        val name = equation.names.first()
        equation.solveFor(name)
        for (other in solved.values) other.eliminate(name, equation)
        solved[name] = equation
    }
    return solved[target].coordinates()
}

private fun locate(target: String, input: String): String {
    val instructions = Instructions()
    for (equation in parse(input)) instructions.add(equation)
    return instructions.solve(target).coordinates()
}

/** Equations, each solved for a different location. */
private class Instructions {
    /**
     * By the location it is solved for. An equation stays as it is when a location in it is solved later: it is then
     * stale, and is brought up to date only when somebody needs it.
     */
    private val solved = HashMap<String, Equation>()

    fun add(equation: Equation) {
        for (name in solvedNames(equation)) equation.eliminate(name, upToDate(name))
        if (equation.saysNothingNew()) return
        // A factor of 1 or -1 keeps whole numbers whole.
        val name = equation.names.firstOrNull { equation.factorOf(it).isUnit } ?: equation.names.first()
        equation.solveFor(name)
        solved[name] = equation
    }

    /** The equation of [target] without any other solved location, or null when nothing was solved for it. */
    fun solve(target: String): Equation? = if (target in solved) upToDate(target) else null

    /**
     * Updates the equation of [name] in place, and before it every stale one it needs, so that nobody has to walk the
     * same chain again. A chain can be as long as the input, hence a stack instead of recursion. It ends because an
     * equation mentions only locations that were solved after its own.
     */
    private fun upToDate(name: String): Equation {
        val waiting = ArrayDeque(listOf(name))
        while (waiting.isNotEmpty()) {
            val current = waiting.last()
            val equation = solved.getValue(current)
            val others = solvedNames(equation, except = current)
            val stale = others.filter { solvedNames(solved.getValue(it), except = it).isNotEmpty() }
            if (stale.isEmpty()) {
                for (other in others) equation.eliminate(other, solved.getValue(other))
                waiting.removeLast()
            } else {
                waiting += stale
            }
        }
        return solved.getValue(name)
    }

    private fun solvedNames(equation: Equation, except: String? = null): List<String> =
        equation.names.filter { it != except && it in solved }
}

/** Unique exactly when no other location is left in the equation. */
private fun Equation?.coordinates(): String {
    if (this == null || names.size > 1) noAnswer("the location is not determined")
    if (!x.isWhole || !y.isWhole) noAnswer("the location is not at whole coordinates")
    return "${x.numerator},${y.numerator}"
}

/**
 * What an instruction says about the locations: the sum of factor · location is ([x], [y]). Both axes have the same
 * factors.
 */
private class Equation(var x: Fraction, var y: Fraction) {
    /** Never zero. Linked, because the order decides which location an equation is solved for. */
    private val factors = LinkedHashMap<String, Fraction>()

    val names: Set<String> get() = factors.keys

    fun factorOf(name: String): Fraction = factors[name] ?: ZERO

    /** One instruction can name a location twice. */
    fun add(factor: Fraction, name: String): Equation {
        val sum = factorOf(name) + factor
        if (sum == ZERO) factors.remove(name) else factors[name] = sum
        return this
    }

    /** Removes the location [name] with the help of [solution], which is solved for it. */
    fun eliminate(name: String, solution: Equation) {
        val factor = -(factors[name] ?: return)
        for ((other, value) in solution.factors) add(value * factor, other)
        x += solution.x * factor
        y += solution.y * factor
    }

    /** Scales the equation so that the factor of [name] is 1. */
    fun solveFor(name: String) {
        val scale = factorOf(name).reciprocal()
        if (scale == ONE) return
        for (entry in factors) entry.setValue(entry.value * scale)
        x *= scale
        y *= scale
    }

    /** Without locations it reads 0 = 0, or it contradicts the instructions before it. */
    fun saysNothingNew(): Boolean {
        if (factors.isNotEmpty()) return false
        if (x != ZERO || y != ZERO) malformed("the instructions contradict each other")
        return true
    }
}

/** In lowest terms, with a positive denominator. */
private data class Fraction(val numerator: Long, val denominator: Long = 1) {
    val isWhole get() = denominator == 1L
    val isUnit get() = isWhole && (numerator == 1L || numerator == -1L)

    operator fun unaryMinus() = Fraction(0L minusExact numerator, denominator)

    operator fun plus(other: Fraction): Fraction {
        val common = gcd(denominator, other.denominator)
        val scale = other.denominator / common
        val otherScale = denominator / common
        val sum = (numerator timesExact scale) plusExact (other.numerator timesExact otherScale)
        return reduced(sum, denominator timesExact scale)
    }

    /** Cancels first, so that it overflows only when the product itself does not fit. */
    operator fun times(other: Fraction): Fraction {
        val common = gcd(numerator, other.denominator)
        val otherCommon = gcd(other.numerator, denominator)
        return Fraction(
            (numerator / common) timesExact (other.numerator / otherCommon),
            (denominator / otherCommon) timesExact (other.denominator / common),
        )
    }

    fun reciprocal(): Fraction {
        if (numerator > 0) return Fraction(denominator, numerator)
        return Fraction(-denominator, 0L minusExact numerator)
    }
}

private val ZERO = Fraction(0)
private val ONE = Fraction(1)
private val MINUS_ONE = Fraction(-1)
private val TWO = Fraction(2)

private fun reduced(numerator: Long, denominator: Long): Fraction {
    val divisor = gcd(numerator, denominator)
    return Fraction(numerator / divisor, denominator / divisor)
}

/** The result is at most [positive], so `absoluteValue` cannot meet [Long.MIN_VALUE]. */
private fun gcd(number: Long, positive: Long): Long {
    var a = number
    var b = positive
    while (b != 0L) a = b.also { b = a % b }
    return a.absoluteValue
}

private fun parse(input: String): List<Equation> = input.linesOfWords.map { parseInstruction(it) }

private fun parseInstruction(words: List<String>): Equation {
    val location = location(words[0])
    val isPlacement = words.size == 4 && words[1] == "is" && words[2] == "at"
    val isOffset = words.size == 5 && words[1] == "is" && words[3] == "from"
    val isHalfway = words.size == 6 && words[1] == "is" && words[2] == "between" && words[4] == "and"
    return when {
        isPlacement -> equationWithPoint(words[3]).add(ONE, location)

        isOffset -> equationWithPoint(words[2]).add(ONE, location).add(MINUS_ONE, location(words[4]))

        isHalfway -> Equation(ZERO, ZERO).add(TWO, location)
            .add(MINUS_ONE, location(words[3])).add(MINUS_ONE, location(words[5]))

        else -> malformed("not an instruction: ${words.joinToString(" ").take(60)}")
    }
}

private fun location(name: String): String =
    if (name.all { it in 'A'..'Z' }) name else malformed("not a location: ${name.take(30)}")

private fun equationWithPoint(text: String): Equation {
    val numbers = text.split(',')
    if (numbers.size != 2) malformed("not a pair of numbers: ${text.take(60)}")
    return Equation(Fraction(numbers[0].toNumber()), Fraction(numbers[1].toNumber()))
}
