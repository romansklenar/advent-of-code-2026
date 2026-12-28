enum Day04 {
    static let day = Day(
        4,
        parts: [
            Part(naive: partOneNaive, reference: partOne),
            Part(naive: partTwoNaive, reference: partTwo),
        ],
        examples: [0, 2])

    /// Colours as ASCII bytes.
    typealias Barcode = ArraySlice<UInt8>

    /// Whether some list of `length` instructions, repeated, prints every legible colour.
    typealias Check = (_ length: Int, _ barcode: Barcode) -> Bool

    private static let colours = Array("roygbv".utf8)
    private static let illegible = UInt8(ascii: "?")

    // MARK: Reference: follow one instruction at a time through all its repetitions

    static func partOne(_ input: String) throws -> Int { try instructionsPerLine(input, canPrint) }
    static func partTwo(_ input: String) throws -> Int { try instructionsForAll(input, canPrint) }

    /// Compares with the first legible colour, not with the previous position: `?` matches both `r`
    /// and `g`, which do not match each other.
    private static func canPrint(length: Int, barcode: Barcode) -> Bool {
        for first in barcode.indices.prefix(length) {
            var instruction = illegible
            for position in stride(from: first, to: barcode.endIndex, by: length) {
                let colour = barcode[position]
                if colour == illegible || colour == instruction { continue }
                guard instruction == illegible else { return false }
                instruction = colour
            }
        }
        return true
    }

    // MARK: Naive: read the barcode left to right and fill in the list of instructions

    static func partOneNaive(_ input: String) throws -> Int { try instructionsPerLine(input, canPrintNaive) }
    static func partTwoNaive(_ input: String) throws -> Int { try instructionsForAll(input, canPrintNaive) }

    private static func canPrintNaive(length: Int, barcode: Barcode) -> Bool {
        var instructions = [UInt8](repeating: illegible, count: length)
        for (position, colour) in barcode.enumerated() where colour != illegible {
            let instruction = instructions[position % length]
            if instruction != illegible && instruction != colour { return false }
            instructions[position % length] = colour
        }
        return true
    }

    // MARK: Shared

    /// The sum cannot overflow: a list is never longer than its barcode.
    private static func instructionsPerLine(_ input: String, _ canPrint: Check) throws -> Int {
        try parse(input).reduce(0) { $0 + fewestInstructions(for: $1, canPrint) }
    }

    private static func instructionsForAll(_ input: String, _ canPrint: Check) throws -> Int {
        let barcode = Barcode(try parse(input).joined())
        guard !barcode.isEmpty else { throw AoCError.noAnswer }
        return fewestInstructions(for: barcode, canPrint)
    }

    /// `barcode` is not empty. A list as long as the barcode always prints it.
    private static func fewestInstructions(for barcode: Barcode, _ canPrint: Check) -> Int {
        (1..<barcode.count).first { canPrint($0, barcode) } ?? barcode.count
    }

    /// One barcode per line, without the whitespace around it; blank lines are skipped.
    private static func parse(_ input: String) throws -> [Barcode] {
        try Array(input.utf8).split(separator: UInt8(ascii: "\n")).compactMap { line in
            let rest = line.drop(while: isBlank)
            guard let end = rest.lastIndex(where: { !isBlank($0) }) else { return nil }
            let barcode = rest[...end]
            guard barcode.allSatisfy(isColour) else {
                throw AoCError.malformed("not a barcode: \(String(decoding: barcode, as: UTF8.self))")
            }
            return barcode
        }
    }

    private static func isBlank(_ byte: UInt8) -> Bool { byte <= UInt8(ascii: " ") }

    private static func isColour(_ byte: UInt8) -> Bool { byte == illegible || colours.contains(byte) }
}
