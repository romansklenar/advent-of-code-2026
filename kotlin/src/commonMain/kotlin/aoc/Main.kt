package aoc

private const val USAGE = """usage:
  solve [day ...]              answers on the real input, checked against the accepted ones
  solve --startup              nothing: the start-up alone, for cold measurements
  bench --check [day ...]      no timing: only checks that the versions agree
  bench --list [day ...]       every version, one per line: what the next command accepts
  bench <day> <part> <version> the warm time of one version (scripts/bench.sh runs each in its own process)"""

fun main(arguments: Array<String>) {
    val command = arguments.firstOrNull()
    val rest = arguments.drop(1)
    val succeeded = when {
        command == "solve" && rest == listOf("--startup") -> true
        command == "solve" -> solve(selectDays(rest))
        command == "bench" && rest.firstOrNull() == "--check" -> checkVersions(selectDays(rest.drop(1)))
        command == "bench" && rest.firstOrNull() == "--list" -> listVersions(selectDays(rest.drop(1)))
        command == "bench" && rest.size == 3 -> bench(rest[0], rest[1], rest[2])
        else -> usage()
    }
    exit(if (succeeded) 0 else 1)
}

/** The days with these numbers, or all of them; a day that does not exist is an error. */
private fun selectDays(numbers: List<String>): List<Day> =
    if (numbers.isEmpty()) allDays else numbers.map { findDay(it) ?: usage() }

private fun findDay(number: String): Day? = allDays.find { it.number.toString() == number }

private fun bench(day: String, part: String, version: String): Boolean {
    val selectedDay = findDay(day) ?: usage()
    val number = part.toIntOrNull() ?: usage()
    val selectedPart = selectedDay.parts.getOrNull(number - 1) ?: usage()
    val selected = selectedPart.versions.find { it.name == version } ?: usage()
    println("day $day part $part $version: ${measure(selected, selectedDay.benchInput(selectedPart))}")
    return true
}

private fun usage(): Nothing {
    println(USAGE)
    exit(2)
}
