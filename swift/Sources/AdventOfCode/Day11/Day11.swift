enum Day11 {
    static let day = Day(
        11,
        parts: [
            Part(reference: partOne),
            Part(naive: partTwoNaive, reference: partTwo),
        ])

    static let item = 2026

    /// `acc = acc + X` or `acc = X - acc`, possibly with a condition.
    struct Instruction {
        var mirrors: Bool
        var operand: Int
        var condition: Condition?

        func apply(to value: Int) throws(AoCError) -> Int {
            try mirrors ? operand.subtracting(value) : value.adding(operand)
        }

        /// The values that the instruction moves into `range`.
        func undo(_ range: Range<Int>) throws(AoCError) -> Range<Int> {
            if mirrors {
                return try operand.subtracting(
                    range.upperBound - 1)..<operand.subtracting(range.lowerBound - 1)
            }
            return try range.lowerBound.subtracting(operand)..<range.upperBound.subtracting(operand)
        }

        /// A mirror turns the step up between `value - 1` and `value` into a step down between
        /// their images, so the change moves to the image of `value - 1`.
        func move(_ change: Change) throws(AoCError) -> Change {
            let value = try apply(to: change.value)
            return mirrors ? (try value.adding(1), -change.by) : (value, change.by)
        }
    }

    enum Condition {
        case lessThan(Int)
        case greaterThan(Int)

        func holds(for value: Int) -> Bool {
            switch self {
            case .lessThan(let limit): value < limit
            case .greaterThan(let limit): value > limit
            }
        }
    }

    // MARK: Part one: run the program (already the plain simulation, so no naive twin)

    static func partOne(_ input: String) throws -> Int { try run(parse(input), on: item) }

    static func run(_ program: [Instruction], on start: Int) throws(AoCError) -> Int {
        var value = start
        for instruction in program where instruction.condition?.holds(for: value) ?? true {
            value = try instruction.apply(to: value)
        }
        return value
    }

    // MARK: Part two: follow how many starts reach each accumulator value

    /// From `value` upwards, `by` more starts reach each accumulator value.
    typealias Change = (value: Int, by: Int)

    /// The changes are never sorted: a count is a sum over the changes at or below a value.
    static func partTwo(_ input: String) throws -> Int {
        let program = try parse(input)
        let reach = try reach(of: program)
        var changes: [Change] = [(-reach, 1), (try reach.adding(1), -1)]
        for instruction in program {
            let (moving, staying) = try split(changes, by: instruction.condition)
            changes = try moving.map(instruction.move) + staying
        }
        return try count(changes.filter { $0.value <= item })
    }

    /// The changes on the side where the condition holds, and the others. Each side is a complete
    /// step function: below the limit it drops to 0 at the limit, above it starts from 0 there.
    private static func split(
        _ changes: [Change], by condition: Condition?
    ) throws -> (moving: [Change], staying: [Change]) {
        guard let condition else { return (changes, []) }
        let limit =
            switch condition {
            case .lessThan(let limit): limit
            // No value is above Int.max, and no count goes on up to it: it can stay the limit.
            case .greaterThan(let limit): limit == .max ? limit : limit + 1
            }
        var below = changes.filter { $0.value < limit }
        var above = changes.filter { $0.value >= limit }
        let countBelow = try count(below)
        if countBelow != 0 {
            below.append((limit, -countBelow))
            above.append((limit, countBelow))
        }
        if case .lessThan = condition { return (below, above) }
        return (above, below)
    }

    private static func count(_ changes: [Change]) throws -> Int {
        try changes.reduce(0) { try $0.adding($1.by) }
    }

    // MARK: Naive: go backwards from the item, keeping the set of values that end there

    static func partTwoNaive(_ input: String) throws -> Int {
        let program = try parse(input)
        _ = try reach(of: program).adding(1)  // Refuses what the reference refuses.
        var values = RangeSet(item..<item + 1)
        for instruction in program.reversed() {
            let changed = RangeSet(changedValues(instruction.condition))
            let before = RangeSet(try values.ranges.map(instruction.undo))
            values = before.intersection(changed).union(values.subtracting(changed))
        }
        return values.ranges.reduce(0) { $0 + $1.count }
    }

    /// The values for which the condition holds. `Int.max` itself is never reached.
    private static func changedValues(_ condition: Condition?) -> Range<Int> {
        switch condition {
        case nil: .min ..< .max
        case .lessThan(let limit): .min..<limit
        case .greaterThan(let limit): min(limit, .max - 1) + 1 ..< .max
        }
    }

    // MARK: Shared

    /// An instruction changes the distance from 0 by at most |X|, so no start further away than this
    /// can end at the item.
    static func reach(of program: [Instruction]) throws -> Int {
        try program.reduce(item) { reach, instruction in
            guard let change = Int(exactly: instruction.operand.magnitude) else { throw AoCError.overflow }
            return try reach.adding(change)
        }
    }

    static func parse(_ input: String) throws -> [Instruction] {
        try input.linesOfWords.map { words in
            guard let instruction = instruction(words) else {
                throw AoCError.malformed("not an instruction: \(words.joined(separator: " "))")
            }
            return instruction
        }
    }

    private static func instruction(_ words: [Substring]) -> Instruction? {
        guard words.count == 5 || words.count == 9, words[0] == "acc", words[1] == "=" else { return nil }
        let mirrors = words[3] == "-"
        guard mirrors ? words[4] == "acc" : words[2] == "acc" && words[3] == "+",
            let operand = Int(words[mirrors ? 2 : 4])
        else { return nil }
        var instruction = Instruction(mirrors: mirrors, operand: operand)
        if words.count == 9 {
            guard words[5] == "if", words[6] == "acc", let limit = Int(words[8]) else { return nil }
            switch words[7] {
            case "<": instruction.condition = .lessThan(limit)
            case ">": instruction.condition = .greaterThan(limit)
            default: return nil
            }
        }
        return instruction
    }
}
