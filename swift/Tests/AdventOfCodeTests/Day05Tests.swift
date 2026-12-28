import Testing

@testable import AdventOfCode

struct Day05Tests {
    let day = Day05.day
    let partOne = Day05.day.parts[0]
    let partTwo = Day05.day.parts[1]

    @Test func examples() {
        let example = Data.example(day: 5)
        partOne.expect(example, 4268)
        partTwo.expect(example, 35_332_647)
    }

    /// The terms are the distinct values reached.
    @Test func singlePresses() {
        partOne.expect("[3]", 3 + 33 + 333)
        partOne.expect("[0]", 0)
        partOne.expect("[*11]", 0)
        partOne.expect("[bksp]", 0)
        partOne.expect("[oct]", 0)
        partOne.expect("[0->8]", 8)
        partTwo.expect("[4096] [*2]", 4096 + 8192)
        partTwo.expect("[1180] [/7]", 1180 + 168 + 24 + 3)
        partTwo.expect("[1010] [1->8]", 1010 + 8080)
        partTwo.expect("[1230] [oct]", 1230 + 2316 + 4414)
        partTwo.expect("[2604] [bksp]", 2604 + 260 + 26 + 2)
    }

    @Test func replacementsOfSeveralDigits() {
        partTwo.expect("[1212] [12->3]", 1212 + 33)
        // From the left, without overlaps.
        partTwo.expect("[1110] [11->2]", 1110 + 210)
        partTwo.expect("[1111] [11->2]", 1111 + 22)
        // Leading zeros of the result disappear; those of the pattern count.
        partTwo.expect("[1021] [1->0]", 1021 + 20)
        partTwo.expect("[1111] [1->00000]", 1111)
        partTwo.expect("[1212] [00012->3]", 1212)
        partTwo.expect("[1212] [01212->3]", 1212)
    }

    @Test func leadingZerosCountWhenAppended() {
        partOne.expect("[00]", 0)
        partOne.expect("[05]", 5 + 505 + 50505)
        partTwo.expect("[3] [00012]", 3 + 33 + 333 + 3333 + 12 + 123 + 1233)
    }

    /// Part one is not part two's search cut after three presses: its display has no limit.
    @Test func displayLimit() {
        partOne.expect("[12]", 12 + 1212 + 121_212)
        partTwo.expect("[12]", 12 + 1212)
        partOne.expect(
            "[9999] [*2]",
            9999 + 19_998 + 39_996 + 99_999_999 + 199_989_999 + 199_999_998 + 999_999_999_999)
        partTwo.expect("[9999] [*2]", 9999)
        partTwo.expect("[10000]", 0)
        // 9999 replaces 12, but the zeros behind it make the result too long.
        partTwo.expect("[1200] [12->9999]", 1200)
    }

    @Test func noButtonsReachOnlyZero() {
        for input in ["", "\n", " \r\n\r\n"] {
            day.expect(input, 0)
        }
    }

    @Test func anyWhitespaceSeparatesButtons() {
        for input in ["\n[12] [bksp]\n\n", "[12]\r\n[bksp]\r\n", "  [12]\t[bksp]"] {
            partOne.expect(input, 1 + 12 + 112 + 121 + 1212 + 121_212)
        }
    }

    @Test func malformedButtons() {
        let tokens = [
            "9", "[", "]", "[]", "[9", "9]", "[9][4]", "[[9]]", "[x]", "[OCT]", "[-9]", "[+9]", "[٣]", "[*]",
            "[*-2]",
            "[*x]", "[**2]", "[/]", "[/0]", "[/00]", "[/-1]", "[->]", "[1->]", "[->1]", "[1->2->3]", "[1-2]",
            "[-1->2]", "[1->x]", "[9223372036854775808]", "[*9223372036854775808]", "[/9223372036854775808]",
            "[1->9223372036854775808]",
        ]
        for token in tokens {
            day.expect("[4] \(token)", throws: .malformed(""))
        }
    }

    @Test func overflow() {
        let max = Int.max
        // The largest operand is fine alone; part one overflows on the second press.
        for input in ["[\(max)]", "[\(max)] [*2]", "[3] [*\(max)]", "[1] [1->\(max)] [0]", "[\(max)] [oct]"] {
            partOne.expect(input, throws: .overflow)
        }
        // Every value fits, only the sum does not.
        partOne.expect("[0->8999999999999999999] [/2]", throws: .overflow)
        partOne.expect("[0->8999999999999999999]", 8_999_999_999_999_999_999)
        partOne.expect("[*\(max)]", 0)
        // In part two such a press does nothing.
        partTwo.expect("[\(max)]", 0)
        partTwo.expect("[3000] [*\(max)]", 3000)
        partTwo.expect("[1000] [1->\(max)]", 1000)
        partTwo.expect("[3] [/\(max)] [*\(max)]", 3 + 33 + 333 + 3333)
    }

    @Test func versionsAgreeOnRandomButtons() {
        var random = SeededGenerator(seed: 5)
        // Few different digits, so that replacements often match, also with leading zeros.
        func number() -> String {
            (0..<Int.random(in: 1...3, using: &random)).map { _ in "\("0125".randomElement(using: &random)!)"
            }.joined()
        }
        for _ in 0..<120 {
            let buttons = (0..<Int.random(in: 1...5, using: &random)).map { _ in
                switch Int.random(in: 0..<7, using: &random) {
                case 0, 1: "[\(number())]"
                case 2: "[*\(number())]"
                case 3: "[/\(Int.random(in: 1...12, using: &random))]"
                case 4: "[\(number())->\(number())]"
                case 5: "[oct]"
                default: "[bksp]"
                }
            }
            let input = buttons.joined(separator: " ")
            day.expectAgreement(input)
        }
    }
}
