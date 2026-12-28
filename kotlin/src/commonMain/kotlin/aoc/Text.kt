package aoc

// Splitting by index: a regular expression is about 1.4 times slower on day 1. Every character up to the
// space separates words, so also the \r of a \r\n.

/** The words of the whole text. */
val String.words: List<String>
    get() {
        val words = mutableListOf<String>()
        var start = 0
        for (end in 0..length) {
            if (end < length && this[end] > ' ') continue
            if (end > start) words += substring(start, end)
            start = end + 1
        }
        return words
    }

/** The words of every line that is not blank. Only `\n` ends a line; `lineSequence` would also split at a lone `\r`. */
val String.linesOfWords: List<List<String>>
    get() = split('\n').map { it.words }.filter { it.isNotEmpty() }

/**
 * The integer, with an optional sign (`+7` too), else "malformed", also when it does not fit a [Long].
 * [toLongOrNull] alone would accept the digits of every script.
 */
fun String.toNumber(): Long =
    (if (all { it <= '9' }) toLongOrNull() else null) ?: malformed("not a 64-bit integer: ${take(30)}")

/** Fails as "malformed" when there is a character other than those of [allowed]. */
fun String.requireOnly(allowed: String) {
    val other = find { it !in allowed } ?: return
    malformed("unknown character '$other'")
}
