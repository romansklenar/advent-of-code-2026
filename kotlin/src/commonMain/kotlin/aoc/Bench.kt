package aoc

import kotlin.concurrent.Volatile
import kotlin.math.max
import kotlin.math.roundToLong
import kotlin.time.Duration
import kotlin.time.Duration.Companion.milliseconds
import kotlin.time.Duration.Companion.seconds
import kotlin.time.DurationUnit
import kotlin.time.TimeSource
import kotlin.time.measureTime

private val SAMPLE = 10.milliseconds
private val WARM_UP_ROUND = 500.milliseconds
private val WARM_UP_LIMIT = 20.seconds

/** So many rounds in a row must take the same time, give or take [STEADY]. */
private const val STEADY_ROUNDS = 5
private const val STEADY = 0.03

/** Results go here, so that no compiler can drop the measured call. */
@Volatile
private var sink: Outcome? = null

/** Every version of every part gives the same outcome: an answer, but an example may also lack one. */
internal fun checkVersions(days: List<Day>): Boolean {
    var succeeded = true
    for (day in days) {
        for ((index, part) in day.parts.withIndex()) {
            val outcomes = part.outcomes(day.benchInput(part))
            val agree = outcomes.values.distinct().size == 1
            val answered = outcomes.values.all { it is Outcome.Answer } ||
                (Data.input(day.number) == null && outcomes.values.none { it is Outcome.Crash })
            if (!agree || !answered) succeeded = false
            val refusal = if (outcomes.size < part.versions.size) " (naive refuses)" else ""
            val result = if (agree &&
                answered
            ) {
                outcomes.keys.joinToString(" == ") + refusal
            } else {
                "✗ they disagree or fail"
            }
            println("day ${day.number} part ${index + 1}: $result")
        }
    }
    return succeeded
}

internal fun listVersions(days: List<Day>): Boolean {
    for (day in days) {
        for ((index, part) in day.parts.withIndex()) {
            for (version in part.versions) println("${day.number} ${index + 1} ${version.name}")
        }
    }
    return true
}

/**
 * The warm time of one call: the median of 21 samples of at least 10 ms (5 samples for calls over 100 ms).
 *
 * The JVM starts by interpreting and compiles hot code in steps, so the call first repeats in rounds of half a
 * second until five rounds in a row agree within 3 %, for 20 s at most. The processor time tells how much the other
 * threads (compiler, garbage collector) worked during the samples: 1.0× is one busy thread.
 */
internal fun measure(version: Version, input: String): String {
    val start = TimeSource.Monotonic.markNow()
    val firstCall = timeOf(1, version, input)
    if (sink?.isRefusal == true) return "refuses this input"
    val rounds = mutableListOf<Duration>()
    var isSteady = false
    do {
        rounds += round(version, input)
        val last = rounds.takeLast(STEADY_ROUNDS)
        isSteady = last.size == STEADY_ROUNDS && last.max() <= last.min() * (1 + STEADY)
    } while (!isSteady && start.elapsedNow() < WARM_UP_LIMIT)
    val warmUp = start.elapsedNow()

    val calls = max(1, (SAMPLE * 1.2 / rounds.last()).toInt())
    val count = if (rounds.last() > SAMPLE * 10) 5 else 21
    val processorStart = processorTime()
    val sampling = TimeSource.Monotonic.markNow()
    val samples = List(count) { timeOf(calls, version, input) / calls }.sorted()
    val load = (processorTime() - processorStart) / sampling.elapsedNow()
    val steadiness = if (isSteady) "" else ", NOT STEADY"
    return "${format(samples[count / 2])}  (first call ${format(firstCall)}, " +
        "warm-up ${format(warmUp)}$steadiness, processor ${twoDecimals(load)}×)"
}

/** The mean time of one call over a warm-up round. */
private fun round(version: Version, input: String): Duration {
    val start = TimeSource.Monotonic.markNow()
    var calls = 0
    do {
        sink = version.outcome(input)
        calls++
    } while (start.elapsedNow() < WARM_UP_ROUND)
    return start.elapsedNow() / calls
}

private fun timeOf(calls: Int, version: Version, input: String): Duration =
    measureTime { repeat(calls) { sink = version.outcome(input) } }

private fun format(time: Duration): String = when {
    time < 1.milliseconds / 1000 -> "${time.inWholeNanoseconds} ns"
    time < 1.milliseconds -> "${twoDecimals(time.toDouble(DurationUnit.MICROSECONDS))} µs"
    else -> "${twoDecimals(time.toDouble(DurationUnit.MILLISECONDS))} ms"
}

/** Not Duration.toString(unit, decimals), which writes a decimal comma where the system does. */
private fun twoDecimals(value: Double): String {
    val hundredths = (value * 100).roundToLong()
    return "${hundredths / 100}.${(hundredths % 100).toString().padStart(2, '0')}"
}
