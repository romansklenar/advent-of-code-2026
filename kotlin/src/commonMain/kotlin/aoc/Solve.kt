package aoc

import kotlin.time.measureTimedValue

/** Prints each part's answer on the real input, whether it is the accepted one, and the time of this first call. */
internal fun solve(days: List<Day>): Boolean {
    var succeeded = true
    for (day in days) {
        val input = Data.input(day.number)
        if (input == null) {
            println("day ${day.number}: the input is missing")
            continue
        }
        for ((index, part) in day.parts.withIndex()) {
            val (outcome, time) = measureTimedValue { part.reference.outcome(input) }
            val accepted = Data.acceptedAnswer(day.number, index + 1)
            val status = when (outcome) {
                is Outcome.Answer if accepted == null -> "${outcome.text}  (no accepted answer)"
                is Outcome.Answer if accepted == outcome.text -> "${outcome.text}  ✓ accepted"
                is Outcome.Answer -> "${outcome.text}  ✗ not the accepted answer"
                is Outcome.Failure -> "✗ $outcome"
                is Outcome.Crash -> "✗ crashed: ${outcome.error}"
            }
            val isWrong = outcome !is Outcome.Answer || (accepted != null && accepted != outcome.text)
            if (isWrong) succeeded = false
            println("day ${day.number} part ${index + 1}: $status  ($time)")
        }
    }
    return succeeded
}
