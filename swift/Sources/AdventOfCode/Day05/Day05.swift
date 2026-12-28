enum Day05 {
    static let day = Day(
        5,
        parts: [
            Part(naive: partOneNaive, reference: partOne),
            Part(
                naive: partTwoNaive, reference: partTwo, best: partTwoBest),
        ])

    /// Digits as values 0...9: leading zeros count when they are appended or replaced.
    typealias Digits = [UInt8]

    enum Button {
        case append(Digits)
        case multiply(Int)
        case divide(Int)
        case replace(Digits, with: Digits)
        case octal
        case backspace

        /// The next displayed value on a screen without a limit; throws `overflow` beyond `Int`.
        func press(_ shown: Int) throws(AoCError) -> Int {
            switch self {
            case .append(let digits): try appending(digits, to: shown)
            case .multiply(let factor): try shown.multiplied(by: factor)
            case .divide(let divisor): shown / divisor
            case .replace(let old, let new): try replacing(old, with: new, in: shown)
            case .octal: try appending(digits(of: shown, radix: 8), to: 0)
            case .backspace: shown / 10
            }
        }
    }

    /// The largest value that part two's screen can show.
    static let displayLimit = 9999

    // MARK: Reference: three levels with a Set; a search over the values 0...9999

    static func partOne(_ input: String) throws -> Int {
        let buttons = try parse(input)
        var seen: Set = [0]
        var level = [0]
        for _ in 1...3 {
            var next: [Int] = []
            for shown in level {
                for button in buttons {
                    let value = try button.press(shown)
                    if seen.insert(value).inserted { next.append(value) }
                }
            }
            level = next
        }
        return try seen.reduce(0) { try $0.adding($1) }
    }

    static func partTwo(_ input: String) throws -> Int {
        let buttons = try parse(input)
        var seen = [Bool](repeating: false, count: displayLimit + 1)
        seen[0] = true
        var queue = [0]
        var head = 0
        while head < queue.count {
            let shown = queue[head]
            head += 1
            for button in buttons {
                // A value beyond Int is beyond the screen too: the button does nothing.
                guard let value = try? button.press(shown), value <= displayLimit, !seen[value] else {
                    continue
                }
                seen[value] = true
                queue.append(value)
            }
        }
        return queue.reduce(0, +)
    }

    private static func appending(_ digits: Digits, to value: Int) throws(AoCError) -> Int {
        var result = value
        for digit in digits { result = try result.multiplied(by: 10).adding(Int(digit)) }
        return result
    }

    /// Replaces from left to right, without overlaps.
    private static func replacing(_ old: Digits, with new: Digits, in value: Int) throws(AoCError) -> Int {
        var result = 0
        var rest = digits(of: value)[...]
        while let first = rest.first {
            if rest.starts(with: old) {
                result = try appending(new, to: result)
                rest.removeFirst(old.count)
            } else {
                result = try appending([first], to: result)
                rest.removeFirst()
            }
        }
        return result
    }

    private static func digits(of value: Int, radix: Int = 10) -> Digits {
        var digits: Digits = []
        var rest = value
        repeat {
            digits.append(UInt8(rest % radix))
            rest /= radix
        } while rest > 0
        digits.reverse()
        return digits
    }

    // MARK: Naive: press the labels on the display as text; every sequence of three, or until nothing is new

    static func partOneNaive(_ input: String) throws -> Int {
        let labels = try labels(input)
        var seen: Set<Int> = []
        func visit(_ shown: Int, pressesLeft: Int) throws {
            seen.insert(shown)
            if pressesLeft == 0 { return }
            for label in labels {
                guard let value = pressNaive(label, shown) else { throw AoCError.overflow }
                try visit(value, pressesLeft: pressesLeft - 1)
            }
        }
        try visit(0, pressesLeft: 3)
        return try seen.reduce(0) { try $0.adding($1) }
    }

    static func partTwoNaive(_ input: String) throws -> Int {
        let labels = try labels(input)
        var seen: Set = [0]
        var before = 0
        while seen.count > before {
            before = seen.count
            for shown in seen {
                for label in labels {
                    if let value = pressNaive(label, shown), value <= displayLimit { seen.insert(value) }
                }
            }
        }
        return seen.reduce(0, +)
    }

    /// The next displayed value, or nil beyond `Int`. The label is known to be well-formed.
    private static func pressNaive(_ label: Substring, _ shown: Int) -> Int? {
        let text = String(shown)
        switch label {
        case "oct": return Int(String(shown, radix: 8))
        case "bksp": return Int(text.dropLast()) ?? 0
        default: break
        }
        let sides = label.split(separator: "->")
        if sides.count == 2 { return Int(text.replacing(sides[0], with: sides[1])) }
        guard let operand = Int(label.drop { "*/".contains($0) }) else { return nil }
        switch label.first {
        case "*":
            let (product, overflow) = shown.multipliedReportingOverflow(by: operand)
            return overflow ? nil : product
        case "/": return shown / operand
        default: return shown == 0 ? operand : Int(text + label)
        }
    }

    /// The labels without their brackets, all checked by `parse`.
    private static func labels(_ input: String) throws -> [Substring] {
        _ = try parse(input)
        return input.words.map { $0.dropFirst().dropLast() }
    }

    // MARK: Parsing

    static func parse(_ input: String) throws -> [Button] { try input.words.map(button) }

    private static func button(_ token: Substring) throws -> Button {
        guard token.first == "[", token.last == "]" else {
            throw AoCError.malformed("not a button: \(token)")
        }
        let label = token.dropFirst().dropLast()
        switch label {
        case "oct": return .octal
        case "bksp": return .backspace
        default: break
        }
        if label.first == "*" { return .multiply(try number(label.dropFirst())) }
        if label.first == "/" {
            let divisor = try number(label.dropFirst())
            guard divisor != 0 else { throw AoCError.malformed("division by zero: \(token)") }
            return .divide(divisor)
        }
        let sides = label.split(separator: "->", omittingEmptySubsequences: false)
        if sides.count == 2 { return .replace(try operand(sides[0]), with: try operand(sides[1])) }
        return .append(try operand(label))
    }

    private static func number(_ text: Substring) throws -> Int { try appending(operand(text), to: 0) }

    /// The digits of a number that fits an `Int`. `Int(text)` alone would also accept a sign.
    private static func operand(_ text: Substring) throws -> Digits {
        let (zero, nine) = (UInt8(ascii: "0"), UInt8(ascii: "9"))
        guard text.utf8.allSatisfy({ (zero...nine).contains($0) }), Int(text) != nil else {
            throw AoCError.malformed("not a number: \(text)")
        }
        return text.utf8.map { $0 - zero }
    }
}
