package aoc

/** What a version makes of an input. */
sealed interface Outcome {
    data class Answer(val text: String) : Outcome

    /** Failures of one kind are equal; [detail] is only for people. */
    class Failure(val kind: ErrorKind, val detail: String = "") : Outcome {
        override fun equals(other: Any?) = other is Failure && other.kind == kind

        override fun hashCode() = kind.hashCode()

        override fun toString() = "${kind.label}: $detail"
    }

    /** A bug: a solution must not throw anything but [AocException]. */
    data class Crash(val error: String) : Outcome
}

/** "Unsupported": the only outcome that a naive version may have while the others answer. */
val Outcome.isRefusal: Boolean get() = this is Outcome.Failure && kind == ErrorKind.UNSUPPORTED

/** One implementation of a part: "naive", "reference" or "best". */
class Version(val name: String, val solve: (String) -> Any) {
    fun outcome(input: String): Outcome = try {
        Outcome.Answer(solve(input).toString())
    } catch (error: AocException) {
        Outcome.Failure(error.kind, error.detail)
    } catch (error: Throwable) {
        Outcome.Crash(error.toString())
    }
}

/**
 * A puzzle part with its versions. [reference] is what `solve` runs and the "same algorithm" benchmark measures;
 * [naive] is the oracle for the others.
 */
class Part(
    reference: (String) -> Any,
    naive: ((String) -> Any)? = null,
    best: ((String) -> Any)? = null,
    val example: Int = 0,
) {
    val naive = naive?.let { Version("naive", it) }
    val reference = Version("reference", reference)
    val best = best?.let { Version("best", it) }
    val versions = listOfNotNull(this.naive, this.reference, this.best)

    /**
     * Every version's outcome on [input] by its name. A naive version may refuse an input that would take it too
     * long ("unsupported"); it is then left out. No other version may abstain.
     */
    fun outcomes(input: String): Map<String, Outcome> = versions.associate { it.name to it.outcome(input) }
        .filterNot { (name, outcome) -> name == naive?.name && outcome.isRefusal }
}

/**
 * A day with its parts. [examples] names the example of each part (`NN.txt` is 0, `NN-P.txt` is P) that
 * benchmarks use when the real input is missing.
 */
class Day(val number: Int, vararg val parts: Part) {
    /** The real input, else the part's example (CI has no real inputs). */
    fun benchInput(part: Part): String = Data.input(number) ?: Data.example(number, part.example)
}
