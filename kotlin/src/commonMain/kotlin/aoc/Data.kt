package aoc

/** The puzzle data every language shares. */
object Data {
    /**
     * `AOC_DATA`, else `../data`, as every command runs from `kotlin/`. Fails when there are no examples, so that a
     * wrong path cannot silently skip the checks of the accepted answers.
     */
    private val directory: String by lazy {
        val directory = environment("AOC_DATA") ?: "../data"
        checkNotNull(readFile("$directory/examples/01.txt")) { "no puzzle data in $directory; set AOC_DATA" }
        directory
    }

    /** The real input, or null when it is missing or blank (inputs are gitignored). */
    fun input(day: Int): String? = read("inputs/${twoDigits(day)}.txt")?.takeIf { it.isNotBlank() }

    /** `examples/NN.txt`, or `NN-P.txt` for an extra example. They are committed, so a missing one is a bug. */
    fun example(day: Int, extra: Int = 0): String {
        val name = twoDigits(day) + if (extra > 0) "-$extra" else ""
        return checkNotNull(read("examples/$name.txt")) { "no example $name.txt" }
    }

    /** The accepted answer from `answers.txt` (`NN P answer`), or null when there is none. */
    fun acceptedAnswer(day: Int, part: Int): String? = read("answers.txt").orEmpty().lineSequence()
        .map { it.split(' ', limit = 3) }
        .firstOrNull { it.size == 3 && it[0].toIntOrNull() == day && it[1].toIntOrNull() == part }
        ?.get(2)

    private fun read(path: String): String? = readFile("$directory/$path")

    private fun twoDigits(day: Int) = day.toString().padStart(2, '0')
}
