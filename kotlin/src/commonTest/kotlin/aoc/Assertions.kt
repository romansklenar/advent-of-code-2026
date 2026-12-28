package aoc

import kotlin.test.assertEquals
import kotlin.test.assertTrue

// The assertions every day's tests share. Each runs every version of a part. Only the naive version may refuse an
// input as unsupported, and only where the test says so (naiveMayRefuse): otherwise nothing would be compared.

/** Every version answers [answer]. */
fun Part.expect(input: String, answer: Any, naiveMayRefuse: Boolean = false) =
    check(input, Outcome.Answer(answer.toString()), naiveMayRefuse)

/** Every version fails with this kind of error. */
fun Part.expectError(input: String, kind: ErrorKind, naiveMayRefuse: Boolean = false) =
    check(input, Outcome.Failure(kind), naiveMayRefuse)

/** Every version gives the same answer or the same kind of error as the first one. */
fun Part.expectAgreement(input: String) = check(input, versions.first().outcome(input), naiveMayRefuse = false)

private fun Part.check(input: String, wanted: Outcome, naiveMayRefuse: Boolean) {
    for (version in versions) {
        val outcome = version.outcome(input)
        if (naiveMayRefuse && version == naive && outcome.isRefusal) continue
        val label = "${version.name} on \"${input.take(60).replace("\n", "\\n")}\""
        assertTrue(outcome !is Outcome.Crash, "$label: $outcome")
        assertEquals(wanted, outcome, label)
    }
}

// The same checks for both parts at once.

fun Day.expect(input: String, answer: Any) = parts.forEach { it.expect(input, answer) }

fun Day.expectError(input: String, kind: ErrorKind) = parts.forEach { it.expectError(input, kind) }

fun Day.expectAgreement(input: String) = parts.forEach { it.expectAgreement(input) }

/**
 * Every version of every part gives the accepted answer on the real input, or it is a naive one that refuses it. Does
 * nothing where the input (CI) or the answers (the benchmark VM) are missing. Failures show neither of them.
 */
fun Day.expectAcceptedAnswers() {
    val input = Data.input(number) ?: return
    for ((index, part) in parts.withIndex()) {
        val accepted = Data.acceptedAnswer(number, index + 1) ?: continue
        for ((name, outcome) in part.outcomes(input)) {
            assertTrue(outcome == Outcome.Answer(accepted), "part ${index + 1} $name: not the accepted answer")
        }
    }
}
