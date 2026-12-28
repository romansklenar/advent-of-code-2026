package aoc

import kotlin.math.absoluteValue

// Kotlin's +, - and * wrap around silently. Where values read from the input can leave the range of a Long,
// use these instead: they fail as "unsupported". (Math.addExact and its siblings exist on the JVM only.)

infix fun Long.plusExact(other: Long): Long {
    val sum = this + other
    // Overflow exactly when both operands have the sign that the sum has not.
    if ((this xor sum) and (other xor sum) < 0) overflow()
    return sum
}

infix fun Long.minusExact(other: Long): Long {
    val difference = this - other
    if ((this xor other) and (this xor difference) < 0) overflow()
    return difference
}

infix fun Long.timesExact(other: Long): Long {
    val product = this * other
    // Two factors below 2^31 cannot overflow; only larger ones pay for the division.
    if ((absoluteValue or other.absoluteValue) ushr 31 != 0L) {
        if (this == Long.MIN_VALUE && other == -1L) overflow()
        if (other != 0L && other != -1L && product / other != this) overflow()
    }
    return product
}

private fun overflow(): Nothing = unsupported("a value beyond Long")
