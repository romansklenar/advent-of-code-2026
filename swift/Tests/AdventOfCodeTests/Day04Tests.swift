import Testing

@testable import AdventOfCode

struct Day04Tests {
    let day = Day04.day
    let partOne = Day04.day.parts[0]
    let partTwo = Day04.day.parts[1]

    @Test func examples() {
        partOne.expect(Data.example(day: 4), 16)
        partTwo.expect(Data.example(day: 4, 2), 16)
    }

    /// Both parts agree on a document of one line.
    @Test(arguments: [
        ("r", 1), ("?", 1), ("????", 1), ("rrrr", 1), ("rg", 2), ("??b??", 1), ("oyoyo", 2), ("rgbv", 4),
        // An illegible colour matches its neighbours, but they need not match each other.
        ("?rg", 2), ("r?g", 3), ("r?r?g", 3), ("?r?r", 1), ("r??g", 2), ("?r???g", 3),
    ])
    func singleBarcodes(barcode: String, length: Int) {
        day.expect(barcode, length)
    }

    @Test func aListCanBeAsLongAsTheBarcode() {
        let barcode = String(repeating: "r", count: 5000) + "g"
        day.expect(barcode, 5001)
    }

    @Test func partTwoJoinsTheLines() {
        partOne.expect("rg\nbr\ngb", 6)
        partTwo.expect("rg\nbr\ngb", 3)
        day.expect("r\n?\ng", 3)
    }

    @Test func emptyInput() {
        for input in ["", "\n", " \r\n\t\n"] {
            partOne.expect(input, 0)
            partTwo.expect(input, throws: .noAnswer)
        }
    }

    @Test func whitespaceAroundBarcodes() {
        for input in ["rg\nb?\n", "\n\nrg\n\nb?\n\n", "rg\r\nb?\r\n", "  rg\t\n b? "] {
            day.expect(input, 3)
        }
    }

    @Test func malformedBarcodes() {
        for line in ["x", "R", "rg1", "r g", "r\tg", "r-g", "ř", "r\u{301}", "r\0g"] {
            day.expect("rg\n\(line)\n", throws: .malformed(""))
        }
    }

    @Test func versionsAgreeOnRandomInputs() {
        var random = SeededGenerator(seed: 4)
        for _ in 0..<500 {
            // A repeated list, partly illegible and sometimes with a wrong colour, cut into lines:
            // independent colours would nearly always need a list about as long as the barcode.
            let instructions = (0..<Int.random(in: 1...12, using: &random)).map { _ in
                "roygbv".randomElement(using: &random)!
            }
            let illegible = Double.random(in: 0...0.9, using: &random)
            var input = ""
            for position in 0..<Int.random(in: 1...80, using: &random) {
                if Int.random(in: 0..<10, using: &random) == 0 { input.append("\n") }
                if Double.random(in: 0..<1, using: &random) < illegible {
                    input.append("?")
                } else if Int.random(in: 0..<50, using: &random) == 0 {
                    input.append("roygbv".randomElement(using: &random)!)
                } else {
                    input.append(instructions[position % instructions.count])
                }
            }
            day.expectAgreement(input)
        }
    }
}
