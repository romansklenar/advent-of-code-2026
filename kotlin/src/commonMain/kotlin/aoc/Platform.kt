package aoc

import kotlin.time.Duration

// The few things the common standard library does not have.

/** The text of a file, or null when it does not exist. */
internal expect fun readFile(path: String): String?

internal expect fun environment(name: String): String?

/** The processor time of the whole process so far, all threads (compiler and garbage collector too). */
internal expect fun processorTime(): Duration

internal expect fun exit(status: Int): Nothing
