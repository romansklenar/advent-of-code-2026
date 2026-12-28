import Testing

@testable import AdventOfCode

private let hasInputsAndAnswers = Data.input(day: 1) != nil && Data.acceptedAnswer(day: 1, part: 1) != nil

/// Every version of every part gives the accepted answer on the real input. Skipped where the inputs
/// (CI) or the answers (the benchmark VM) are missing.
@Test(.enabled(if: hasInputsAndAnswers), arguments: allDays.map(\.number))
func acceptedAnswers(day number: Int) throws {
    let day = allDays[number - 1]
    let input = try #require(Data.input(day: number))
    #expect(day.parts.count == (number == 12 ? 1 : 2))
    for (index, part) in day.parts.enumerated() {
        let accepted = try #require(Data.acceptedAnswer(day: number, part: index + 1))
        for (name, outcome) in part.outcomes(input) {
            #expect(outcome == .answer(accepted), "part \(index + 1) \(name)")
        }
    }
}

@Test func checkedArithmeticThrowsInsteadOfTrapping() {
    #expect(throws: AoCError.overflow) { try Int.max.adding(1) }
    #expect(throws: AoCError.overflow) { try Int.min.subtracting(1) }
    #expect(throws: AoCError.overflow) { try Int.min.multiplied(by: -1) }
    #expect((try? Int.max.adding(-1)) == Int.max - 1)
}
