package aoc

/** Why a part has no result. The versions of a part must agree on it. */
enum class ErrorKind(val label: String) {
    /** The input is well-formed but has no answer (e.g. fewer than three distinct IDs on day 1). */
    NO_ANSWER("no answer"),

    /** The input is malformed. */
    MALFORMED("malformed input"),

    /**
     * A well-formed input this solution does not handle: a value beyond [Long], a shape outside the day's
     * model, or a search that would take too much time or memory.
     */
    UNSUPPORTED("unsupported input"),
}

/** The only exception a solution throws; it never crashes on an input and never returns a silently wrong value. */
class AocException(val kind: ErrorKind, val detail: String) : Exception("${kind.label}: $detail")

fun noAnswer(detail: String): Nothing = throw AocException(ErrorKind.NO_ANSWER, detail)

fun malformed(detail: String): Nothing = throw AocException(ErrorKind.MALFORMED, detail)

fun unsupported(detail: String): Nothing = throw AocException(ErrorKind.UNSUPPORTED, detail)
