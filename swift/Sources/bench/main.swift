// Warm benchmarks: the time of one call in a running process, for every version of every part.
//
//   bench            every day
//   bench 1 7        days 1 and 7
//   bench --check    no timing: only checks that the versions agree
//
// Each number is the median of 21 samples; a sample repeats the call for at least 10 ms. A call
// slower than 100 ms gets 5 samples. Runs on the real input, or on the example when it is missing.
import AdventOfCode

#if canImport(Darwin)
    import Darwin
#elseif canImport(Glibc)
    import Glibc
#endif

setvbuf(stdout, nil, _IOLBF, 0)
let arguments = CommandLine.arguments.dropFirst()
let checkOnly = arguments.contains("--check")
let selected = arguments.compactMap { Int($0) }
let days = allDays.filter { selected.isEmpty || selected.contains($0.number) }
guard selected.count + (checkOnly ? 1 : 0) == arguments.count,
    selected.isEmpty || days.count == Set(selected).count
else {
    print("usage: bench [--check] [day ...]")
    exit(2)
}

@inline(never) func consume(_ outcome: Outcome) {}

func seconds(of calls: Int, _ version: Version, _ input: String) -> Double {
    let clock = ContinuousClock()
    let time = clock.measure { for _ in 0..<calls { consume(version.outcome(input)) } }
    return Double(time.components.seconds) + Double(time.components.attoseconds) * 1e-18
}

/// The median time of one call, in seconds.
func measure(_ version: Version, _ input: String) -> Double {
    var calls = 1
    var time = seconds(of: calls, version, input)
    while time < 0.01 {
        calls = max(calls * 2, Int(Double(calls) * 0.012 / max(time, 1e-9)))
        time = seconds(of: calls, version, input)
    }
    let samples = (0..<(time > 0.1 ? 5 : 21)).map { _ in seconds(of: calls, version, input) / Double(calls) }
    return samples.sorted()[samples.count / 2]
}

func format(_ seconds: Double) -> String {
    let (value, unit) =
        seconds < 1e-6
        ? (seconds * 1e9, "ns") : seconds < 1e-3 ? (seconds * 1e6, "µs") : (seconds * 1e3, "ms")
    let hundredths = Int((value * 100).rounded())
    return "\(hundredths / 100).\(hundredths % 100 < 10 ? "0" : "")\(hundredths % 100) \(unit)"
}

var failed = false
for day in days {
    for (index, part) in day.parts.enumerated() {
        let label = "day \(day.number) part \(index + 1)"
        let input = day.benchInput(part: index + 1)
        let outcomes = part.outcomes(input)
        // Every version must agree. The real input must have an answer; an example of the other part need not.
        let first = outcomes[0].outcome
        let isAnswer = if case .answer = first { true } else { false }
        guard outcomes.allSatisfy({ $0.outcome == first }), isAnswer || Data.input(day: day.number) == nil
        else {
            print("\(label): the versions disagree or fail")
            failed = true
            continue
        }
        let names = outcomes.map(\.name)
        if checkOnly {
            let refusal = names.count < part.versions.count ? " (naive refuses)" : ""
            print("\(label): \(names.joined(separator: " == "))\(refusal)")
            continue
        }
        for version in part.versions {
            let result = names.contains(version.name) ? format(measure(version, input)) : "refuses this input"
            print("\(label) \(version.name): \(result)")
        }
    }
}
exit(failed ? 1 : 0)
