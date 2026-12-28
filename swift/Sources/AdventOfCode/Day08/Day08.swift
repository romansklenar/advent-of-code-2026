enum Day08 {
    static let day = Day(
        8,
        parts: [
            Part(naive: partOneNaive, reference: partOne),
            Part(naive: partTwoNaive, reference: partTwo),
        ])

    /// What part two adds to the password start.
    static let secondStart = 100_000_000_000_000

    /// The password is built in memory, so its length is limited.
    static let maxLength = 1 << 20

    /// Up to this position the step is below 2^31, so `lengthAfter` cannot overflow.
    static let maxPosition = 1 << 60

    // MARK: Reference: trace each letter back to the seed

    static func partOne(_ input: String) throws -> String { try password(input) }
    static func partTwo(_ input: String) throws -> String { try password(input, startingLater: secondStart) }

    private static func password(_ input: String, startingLater offset: Int = 0) throws -> String {
        let (seed, positions) = try parse(input, startingLater: offset)
        return String(decoding: positions.map { letter(at: $0, seed: seed) }, as: UTF8.self)
    }

    /// The letter at a position (from 1) of the extended string. A letter beyond the seed is a copy
    /// of an earlier one, for position p at most about 2√(2p), so a few jumps reach the seed.
    static func letter(at position: Int, seed: [UInt8]) -> UInt8 {
        var position = position
        while position > seed.count {
            let step = step(appending: position, seedLength: seed.count)
            let offset = position - lengthAfter(step - 1, seedLength: seed.count)
            position = 2 * step - offset
        }
        return seed[position - 1]
    }

    /// The first step after which the string reaches `position`, which lies beyond the seed.
    private static func step(appending position: Int, seedLength: Int) -> Int {
        var low = 1
        var high = 1 << 31
        while low < high {
            let middle = (low + high) / 2
            if lengthAfter(middle, seedLength: seedLength) < position {
                low = middle + 1
            } else {
                high = middle
            }
        }
        return low
    }

    private static func lengthAfter(_ step: Int, seedLength: Int) -> Int {
        seedLength + step * (step + 1) / 2
    }

    // MARK: Naive: build the string; in part two, where it cannot be stored, walk through the steps

    static func partOneNaive(_ input: String) throws -> String {
        let (seed, positions) = try parse(input)
        guard let start = positions.first, let end = positions.last else { return "" }
        guard end <= 1 << 22 else { throw AoCError.unsupported("a string too long to build") }
        return String(decoding: extend(seed, to: end)[(start - 1)..<end], as: UTF8.self)
    }

    /// Runs whole steps until the string has at least `length` letters.
    static func extend(_ seed: [UInt8], to length: Int) -> [UInt8] {
        var string = seed
        var step = 1
        while string.count < length {
            string += string[(step - 1)..<(2 * step - 1)].reversed()
            step += 1
        }
        return string
    }

    static func partTwoNaive(_ input: String) throws -> String {
        let (seed, positions) = try parse(input, startingLater: secondStart)
        guard let end = positions.last else { return "" }
        guard end <= 1 << 48, positions.count <= 64 else {
            throw AoCError.unsupported("too many steps to walk through")
        }
        return String(decoding: positions.map { letterNaive(at: $0, seed: seed) }, as: UTF8.self)
    }

    private static func letterNaive(at position: Int, seed: [UInt8]) -> UInt8 {
        var position = position
        while position > seed.count {
            var step = 1
            var length = seed.count + 1
            while length < position {
                step += 1
                length += step
            }
            // The step copied its letters in reverse: its last one comes from position `step`.
            position = step + (length - position)
        }
        return seed[position - 1]
    }

    // MARK: Shared

    /// The seed and the password's positions (from 1), all of which exist in the extended string.
    private static func parse(
        _ input: String, startingLater offset: Int = 0
    ) throws -> (seed: [UInt8], positions: Range<Int>) {
        var fields: [String: String] = [:]
        for words in input.linesOfWords {
            let label = words.dropLast().joined(separator: " ")
            guard fields.updateValue(String(words[words.count - 1]), forKey: label) == nil else {
                throw AoCError.malformed("repeated: \(label)")
            }
        }
        guard fields.count == 3, let seed = fields["Seed:"],
            let start = fields["Password start:"].flatMap({ Int($0) }), start >= 1,
            let length = fields["Password length:"].flatMap({ Int($0) }), length >= 0
        else { throw AoCError.malformed("expected a seed, a password start and a password length") }
        guard seed.utf8.allSatisfy({ UInt8(ascii: "a")...UInt8(ascii: "z") ~= $0 | 0x20 }) else {
            throw AoCError.malformed("not letters: \(seed)")
        }

        // An empty password reads no letter, so its start does not matter.
        guard length > 0 else { return (Array(seed.utf8), 1..<1) }
        guard length <= maxLength else { throw AoCError.unsupported("a password of \(length) letters") }
        let first = try start.adding(offset)
        let end = try first.adding(length)
        guard end - 1 <= maxPosition else { throw AoCError.unsupported("a password beyond position 2^60") }
        // Step 1 doubles a single letter; step 2 would need a third one, so the string ends there.
        guard seed.utf8.count > 1 || end - 1 <= 2 else { throw AoCError.noAnswer }
        return (Array(seed.utf8), first..<end)
    }
}
