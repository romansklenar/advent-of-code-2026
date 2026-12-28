import Testing

@testable import AdventOfCode

struct Day02Tests {
    let day = Day02.day
    let partOne = Day02.day.parts[0]
    let partTwo = Day02.day.parts[1]

    @Test func examples() {
        partOne.expect(Data.example(day: 2), 16)
        partTwo.expect(Data.example(day: 2, 2), 32)
    }

    @Test func furtherExamples() {
        partOne.expect("roygbv", 11)
        partOne.expect("vbgyor", 30)
        partOne.expect("vvvvvv", 35)
        partTwo.expect("vrvbvg", 33)
        partTwo.expect("groovyyoyo", 55)
        partTwo.expect("roygbvroygbvroygbv", 103)
    }

    @Test func singleInstructions() {
        for (colour, distance) in [("r", 6), ("o", 1), ("y", 2), ("g", 3), ("b", 4), ("v", 5)] {
            day.expect(colour, distance)
        }
    }

    @Test func onlyRedIsWholeLaps() {
        day.expect("rrrr", 24)
    }

    @Test func emptyProgramTravelsNothing() {
        for input in ["", "\n", "\r\n\r\n", " \t"] {
            day.expect(input, 0)
        }
    }

    @Test func whitespaceIsSkippedAnywhere() {
        for input in ["obbvb\n", "obbvb\r\n", "\n\n obbvb \n", "ob\nbv\r\nb", "o b\tb\u{C}vb"] {
            partOne.expect(input, 16)
            partTwo.expect(input, 25)
        }
    }

    @Test func malformedColours() {
        for colour in ["x", "R", "1", "-", "\u{B}", "\0", "\u{A0}", "ř", "r\u{301}"] {
            day.expect("ro\(colour)y", throws: .malformed(""))
        }
    }

    @Test func naivePartTwoRefusesLongPrograms() throws {
        let longest = String(repeating: "r", count: Day02.naiveLimit)
        #expect(partTwo.naive?.outcome(longest + "r") == .unsupported)
        #expect(try Day02.partTwo(longest + "r") == 6 * (Day02.naiveLimit + 1))
        // The newline is not an instruction, so it does not count towards the limit.
        #expect(try Day02.partTwoNaive(longest + "\n") == 6 * Day02.naiveLimit)
    }

    @Test func versionsAgreeOnEveryShortProgram() {
        var programs = [""]
        for _ in 0...5 {
            for program in programs {
                day.expectAgreement(program)
            }
            programs = programs.flatMap { program in "roygbv".map { program + String($0) } }
        }
    }

    @Test func versionsAgreeOnRandomPrograms() {
        var random = SeededGenerator(seed: 2)
        for _ in 0..<500 {
            // Often only a few of the colours, so that the lowest one differs.
            let colours = "roygbv".shuffled(using: &random).prefix(Int.random(in: 1...6, using: &random))
            let length = Int.random(in: 6...80, using: &random)
            let program = String((0..<length).map { _ in colours.randomElement(using: &random)! })
            day.expectAgreement(program)
        }
    }
}
