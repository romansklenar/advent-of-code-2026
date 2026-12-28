/// Part two's search with presses that never leave integers: the reference builds an array of digits for
/// every replacement and octal reading.
extension Day05 {
    static func partTwoBest(_ input: String) throws -> Int {
        let buttons = try parse(input).map(CappedButton.init)
        var seen = [Bool](repeating: false, count: displayLimit + 1)
        seen[0] = true
        var queue = [0]
        queue.reserveCapacity(seen.count)
        var head = 0
        while head < queue.count {
            let shown = queue[head]
            head += 1
            for button in buttons {
                let value = button.press(shown)
                guard value <= displayLimit, !seen[value] else { continue }
                seen[value] = true
                queue.append(value)
            }
        }
        return queue.reduce(0, +)
    }

    /// A number and 10 to the number of its digits, both capped at a value of five digits or more. On a
    /// display of four digits that changes no result, and no product can overflow.
    private struct Operand {
        static let cap = 100_000
        var value = 0
        var scale = 1

        init(_ digits: Digits) {
            for digit in digits {
                value = min(value * 10 + Int(digit), Self.cap)
                scale = min(scale * 10, Self.cap)
            }
        }
    }

    private enum CappedButton {
        case append(Operand)
        case multiply(Int)
        case divide(Int)
        case replace(Operand, with: Operand)
        case octal
        case backspace

        init(_ button: Button) {
            self =
                switch button {
                case .append(let digits): .append(Operand(digits))
                case .multiply(let factor): .multiply(min(factor, Operand.cap))
                case .divide(let divisor): .divide(divisor)
                case .replace(let old, let new): .replace(Operand(old), with: Operand(new))
                case .octal: .octal
                case .backspace: .backspace
                }
        }

        /// The next displayed value; any value above the display's limit stands for "too large".
        func press(_ shown: Int) -> Int {
            switch self {
            case .append(let number): shown * number.scale + number.value
            case .multiply(let factor): shown * factor
            case .divide(let divisor): shown / divisor
            case .replace(let old, let new): replacing(old, with: new, in: shown)
            case .octal: octalReading(of: shown)
            case .backspace: shown / 10
            }
        }
    }

    /// Reads the digits from the left; `scale` is 10 to the number of digits still in `rest`.
    private static func replacing(_ old: Operand, with new: Operand, in shown: Int) -> Int {
        var rest = shown
        var scale = 10
        while scale <= shown { scale *= 10 }
        var result = 0
        while scale > 1, result <= displayLimit {
            if scale >= old.scale, rest / (scale / old.scale) == old.value {
                scale /= old.scale
                result = result * new.scale + new.value
            } else {
                scale /= 10
                result = result * 10 + rest / scale
            }
            rest %= scale
        }
        return result
    }

    private static func octalReading(of shown: Int) -> Int {
        var (rest, place, result) = (shown, 1, 0)
        while rest > 0 {
            result += (rest % 8) * place
            rest /= 8
            place *= 10
        }
        return result
    }
}
