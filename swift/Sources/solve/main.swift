// Solves days on the real input: prints each answer, its time and whether it is the accepted one.
//
//   solve            every day
//   solve 1 7        days 1 and 7
//   solve --startup  nothing: the start-up alone, for cold measurements
import AdventOfCode

#if canImport(Darwin)
    import Darwin
#elseif canImport(Glibc)
    import Glibc
#endif

let arguments = CommandLine.arguments.dropFirst()
if arguments.first == "--startup" { exit(0) }
let selected = arguments.compactMap { Int($0) }
let days = allDays.filter { selected.isEmpty || selected.contains($0.number) }
guard selected.count == arguments.count, selected.isEmpty || days.count == Set(selected).count else {
    print("usage: solve [--startup | day ...]")
    exit(2)
}

var failed = false
for day in days {
    guard let input = Data.input(day: day.number) else {
        print("day \(day.number): the input is missing")
        continue
    }
    for (index, part) in day.parts.enumerated() {
        let clock = ContinuousClock()
        let start = clock.now
        let outcome = part.reference.outcome(input)
        let time = clock.now - start
        let accepted = Data.acceptedAnswer(day: day.number, part: index + 1)
        let status: String
        switch outcome {
        case .answer(let answer) where accepted == nil || accepted == answer:
            status = "\(answer)  \(accepted == nil ? "(no accepted answer yet)" : "✓ accepted")"
        case .answer(let answer):
            status = "\(answer)  ✗ not the accepted answer"
            failed = true
        case .failure(let kind):
            status = "error: \(kind)"
            failed = true
        }
        print("day \(day.number) part \(index + 1): \(status)  (\(time))")
    }
}
exit(failed ? 1 : 0)
