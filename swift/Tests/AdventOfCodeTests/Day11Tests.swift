import Testing

@testable import AdventOfCode

struct Day11Tests {
    let day = Day11.day
    let partOne = Day11.day.parts[0]
    let partTwo = Day11.day.parts[1]

    @Test func examples() {
        let example = Data.example(day: 11)
        partOne.expect(example, 3545)
        partTwo.expect(example, 40)
        #expect(partTwo.outcomes(example).count == 2, "the naive version must not refuse the example")
    }

    @Test func emptyProgramIsTheIdentity() {
        for input in ["", "\n\n", "\r\n"] {
            partOne.expect(input, 2026)
            partTwo.expect(input, 1)
        }
    }

    @Test func singleInstructions() {
        for (line, result, starts) in [
            ("acc = acc + -26", 2000, 1),
            ("acc = 26 - acc", -2000, 1),
            // Both x and -x end at 2026.
            ("acc = 0 - acc if acc < 0", 2026, 2),
            // 2026 moves away, and nothing lands on it.
            ("acc = acc + 1 if acc > 2025", 2027, 0),
        ] {
            partOne.expect(line, result)
            partTwo.expect(line, starts)
        }
    }

    @Test func conditionsAreStrict() {
        partOne.expect("acc = acc + 1 if acc < 2026", 2026)
        partOne.expect("acc = acc + 1 if acc < 2027", 2027)
        partOne.expect("acc = acc + 1 if acc > 2026", 2026)
        partOne.expect("acc = acc + 1 if acc > 2025", 2027)
        // 2025 joins 2026, or 2026 leaves as well.
        partTwo.expect("acc = acc + 1 if acc < 2026", 2)
        partTwo.expect("acc = acc + 1 if acc < 2027", 1)
        partTwo.expect("acc = acc + -1 if acc > 2026", 2)
        partTwo.expect("acc = acc + -1 if acc > 2025", 1)
    }

    @Test func blankLinesAndSpacing() {
        let input = "\r\n  acc = acc + 4\t\r\n\r\nacc  =  10 - acc   if acc > 0\r\n"
        partOne.expect(input, -2020)
        // Mirrored values end below 10, the others are not above 0.
        partTwo.expect(input, 0)
    }

    @Test func malformedLines() {
        for line in [
            "x", "acc", "acc = acc + ", "acc = acc + x", "acc = acc - 5", "acc = 5 + acc", "acc = 5 - 5",
            "acc = acc * 5", "acc + acc = 5", "b = acc + 5", "acc = b + 5", "acc = acc + 5 if",
            "acc = acc + 5 if acc = 5", "acc = acc + 5 if acc < x", "acc = acc + 5 if b < 5",
            "acc = acc + 5 when acc < 5", "acc = acc + 5 if acc < 5 6", "acc = acc + 9223372036854775808",
            "acc = acc + 5 if acc > 9223372036854775808",
        ] {
            day.expect("acc = acc + 1\n\(line)", throws: .malformed(""))
        }
    }

    @Test func overflow() {
        partOne.expect("acc = acc + \(Int.max)", throws: .overflow)
        partOne.expect("acc = \(Int.min) - acc", throws: .overflow)
        partOne.expect("acc = acc + \(Int.max) if acc < 0", 2026)
        for operand in [Int.max, Int.min, Int.max - 2026] {
            partTwo.expect("acc = acc + \(operand)", throws: .overflow)
            partTwo.expect("acc = \(operand) - acc", throws: .overflow)
        }
    }

    @Test func limitsAtTheEndsOfInt() {
        for (condition, runs) in [
            ("< \(Int.min)", false), ("> \(Int.min)", true), ("< \(Int.max)", true), ("> \(Int.max)", false),
        ] {
            partOne.expect("acc = acc + 1 if acc \(condition)", runs ? 2027 : 2026)
            partTwo.expect("acc = acc + 1 if acc \(condition)", 1)
        }
    }

    @Test func largeNumbers() {
        partTwo.expect("acc = acc + 4000000000000", 1)
        partTwo.expect("acc = 4000000000000 - acc if acc > 0", 1)
    }

    /// Also against running the program from every start that can reach the item.
    @Test func versionsAgreeOnRandomPrograms() throws {
        var random = SeededGenerator(seed: 11)
        var answers = Set<Int>()
        for _ in 0..<500 {
            // Conditions near 2026 and mirrors near twice that keep the values around the limits.
            let program = (0..<Int.random(in: 0...8, using: &random)).map { _ in
                let near = Int.random(in: -6...6, using: &random)
                var line = Bool.random(using: &random) ? "acc = acc + \(near)" : "acc = \(4052 + near) - acc"
                if Int.random(in: 0..<4, using: &random) > 0 {
                    let limit = 2026 + Int.random(in: -6...6, using: &random)
                    line += " if acc \(Bool.random(using: &random) ? "<" : ">") \(limit)"
                }
                return line
            }
            let input = program.joined(separator: "\n")
            let instructions = try Day11.parse(input)
            let reach = try Day11.reach(of: instructions)
            let answer = try (-reach...reach).count { try Day11.run(instructions, on: $0) == Day11.item }
            partTwo.expect(input, answer)
            answers.insert(answer)
        }
        #expect(answers.isSuperset(of: [0, 1, 2, 3, 4]))
    }
}
