package aoc

import kotlin.random.Random
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse

class SupportTest {
    @Test
    fun checkedArithmeticAgreesWithDoubleWidth() {
        val interesting =
            listOf(0L, 1, -1, 2, -2, 1L shl 31, 1L shl 32, Long.MAX_VALUE, Long.MIN_VALUE, Long.MIN_VALUE + 1)
        val random = Random(1)
        val randoms = List(200) { random.nextLong() shr random.nextInt(64) }
        for (a in interesting + randoms) {
            for (b in interesting + randoms) {
                checkOne(a, b, a.toDouble() + b.toDouble(), a + b) { a plusExact b }
                checkOne(a, b, a.toDouble() - b.toDouble(), a - b) { a minusExact b }
                checkOne(a, b, a.toDouble() * b.toDouble(), a * b) { a timesExact b }
            }
        }
    }

    /** Far from the edge of the range a Double decides whether [compute] must overflow. */
    private fun checkOne(a: Long, b: Long, approximately: Double, wrapped: Long, compute: () -> Long) {
        val result = Version("", { compute() }).outcome("")
        val magnitude = if (approximately < 0) -approximately else approximately
        if (magnitude < 9.2e18) assertEquals(Outcome.Answer(wrapped.toString()), result, "$a, $b")
        if (magnitude > 9.3e18) assertEquals(Outcome.Failure(ErrorKind.UNSUPPORTED), result, "$a, $b")
    }

    @Test
    fun checkedArithmeticAtTheEdge() {
        assertEquals(Long.MAX_VALUE, (Long.MAX_VALUE - 1) plusExact 1)
        assertEquals(Long.MIN_VALUE, (Long.MIN_VALUE + 1) minusExact 1)
        assertEquals(Long.MIN_VALUE, (Long.MIN_VALUE / 2) timesExact 2)
        assertFailsWith<AocException> { Long.MAX_VALUE plusExact 1 }
        assertFailsWith<AocException> { Long.MIN_VALUE minusExact 1 }
        assertFailsWith<AocException> { 0L minusExact Long.MIN_VALUE }
        assertFailsWith<AocException> { Long.MIN_VALUE timesExact -1 }
        assertFailsWith<AocException> { -1L timesExact Long.MIN_VALUE }
        assertFailsWith<AocException> { (Long.MAX_VALUE / 2 + 1) timesExact 2 }
    }

    @Test
    fun wordsAndLines() {
        assertEquals(listOf("a", "bc", "d"), "  a\tbc\r\n\nd ".words)
        assertEquals(emptyList(), " \r\n".words)
        // Control characters separate words, but no other blank does.
        assertEquals(listOf("a", "b\u00a0c\u0085d\u2028e"), "a\u0000b\u00a0c\u0085d\u2028e".words)
        assertEquals(listOf(listOf("a", "b"), listOf("c")), "a\rb\r\n \nc".linesOfWords)
    }

    @Test
    fun numbers() {
        assertEquals(
            listOf(7L, 7L, -7L, Long.MIN_VALUE),
            listOf("7", "+7", "-7", "-9223372036854775808").map { it.toNumber() },
        )
        for (word in listOf("", "-", "7x", "x7", "9223372036854775808", "٣")) {
            assertEquals(ErrorKind.MALFORMED, assertFailsWith<AocException> { word.toNumber() }.kind, word)
        }
    }

    /** The checks must fail when the naive version abstains although the others answer. */
    @Test
    fun aRefusingNaiveVersionDoesNotPassSilently() {
        val part = Part(reference = { 1 }, naive = { unsupported("too large") })
        assertFailsWith<AssertionError> { part.expect("", 1) }
        assertFailsWith<AssertionError> { part.expectAgreement("") }
        part.expect("", 1, naiveMayRefuse = true)
    }

    @Test
    fun differentOutcomesAndCrashesFail() {
        assertFailsWith<AssertionError> { Part(reference = { 1 }, naive = { 2 }).expectAgreement("") }
        assertFailsWith<AssertionError> { Part(reference = { noAnswer("x") }, naive = { 2 }).expectAgreement("") }
        assertFailsWith<AssertionError> { Part(reference = { error("bug") }).expectAgreement("") }
        Part(reference = { unsupported("x") }, naive = { unsupported("y") }).expectAgreement("")
        // The same crash in every version is no agreement either, nor in `bench --check` without real inputs.
        val crashes = Part(reference = { error("bug") }, naive = { error("bug") })
        assertFalse(checkVersions(listOf(Day(1, crashes))))
    }
}
