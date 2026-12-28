enum Day07 {
    static let day = Day(
        7,
        parts: [
            Part(naive: partOneNaive, reference: partOne),
            Part(naive: partTwoNaive, reference: partTwo),
        ],
        examples: [0, 2])

    // MARK: Reference: sparse elimination, ±1 pivots, lazy back-substitution

    static func partOne(_ input: String) throws -> String { try locate("SHOVEL", in: input) }
    static func partTwo(_ input: String) throws -> String { try locate("X", in: input) }

    private static func locate(_ target: String, in input: String) throws -> String {
        let map = try Map(input)
        var solver = Solver(locations: map.names.count)
        for statement in map.statements { try solver.add(statement) }
        guard let target = map.names[target] else { throw AoCError.noAnswer }
        return try position(solver.definition(of: target))
    }

    /// Solves statements one by one, each for one of its locations. A definition may become stale:
    /// it may mention locations defined after it. It is brought up to date only when it is read.
    private struct Solver {
        private var definitions: [Expression?]

        init(locations: Int) { definitions = Array(repeating: nil, count: locations) }

        /// Adds the equation `statement = 0`.
        mutating func add(_ statement: Expression) throws(AoCError) {
            var statement = statement
            for location in defined(in: statement) {
                try update(location)
                try statement.replace(location, with: definitions[location]!)
            }
            // Solving for a location with the coefficient ±1 keeps integers integers.
            guard let pivot = statement.terms.first(where: \.coefficient.isUnit) ?? statement.terms.first
            else { return try checkConsistent(statement) }
            definitions[pivot.location] = try statement.solved(for: pivot)
        }

        /// The up-to-date definition of a location, or nil when no statement was solved for it.
        mutating func definition(of location: Int) throws(AoCError) -> Expression? {
            if definitions[location] != nil { try update(location) }
            return definitions[location]
        }

        /// Rewrites a definition in terms of undefined locations only, after the stale ones it
        /// depends on. An explicit stack, as such a chain can be as long as the input. It ends:
        /// a definition only mentions locations that were defined later, or never.
        private mutating func update(_ location: Int) throws(AoCError) {
            var stack = [location]
            while let location = stack.last {
                let known = defined(in: definitions[location]!)
                let stale = known.filter { !defined(in: definitions[$0]!).isEmpty }
                if stale.isEmpty {
                    for other in known {
                        try definitions[location]!.replace(other, with: definitions[other]!)
                    }
                    stack.removeLast()
                } else {
                    stack += stale
                }
            }
        }

        private func defined(in expression: Expression) -> [Int] {
            expression.terms.map(\.location).filter { definitions[$0] != nil }
        }
    }

    // MARK: Naive: eliminate in a fixed order with the target last, so nothing is substituted back

    static func partOneNaive(_ input: String) throws -> String { try locateNaive("SHOVEL", in: input) }
    static func partTwoNaive(_ input: String) throws -> String { try locateNaive("X", in: input) }

    private static func locateNaive(_ target: String, in input: String) throws -> String {
        let map = try Map(input)
        let target = map.names[target]
        func rank(_ term: Term) -> Int { term.location == target ? -1 : term.location }
        // Each definition mentions only locations of a lower rank than its own.
        var definitions: [Int: Expression] = [:]
        for var statement in map.statements {
            while let pivot = statement.terms.max(by: { rank($0) < rank($1) }) {
                guard let definition = definitions[pivot.location] else {
                    definitions[pivot.location] = try statement.solved(for: pivot)
                    break
                }
                try statement.replace(pivot.location, with: definition)
            }
            if statement.terms.isEmpty { try checkConsistent(statement) }
        }
        return try position(target.flatMap { definitions[$0] })
    }

    // MARK: Shared: what the statements say

    private static func checkConsistent(_ equation: Expression) throws(AoCError) {
        guard equation.x == 0, equation.y == 0 else {
            throw .malformed("statements contradict each other")
        }
    }

    /// The position as `x,y`, when the definition depends on no other location: only then is it the
    /// same in every solution. A position between grid points has no such form.
    private static func position(_ definition: Expression?) throws(AoCError) -> String {
        guard let definition, definition.terms.isEmpty,
            let x = definition.x.integer, let y = definition.y.integer
        else { throw .noAnswer }
        return "\(x),\(y)"
    }

    /// The parsed input. Locations are numbered in the order of their first mention.
    private struct Map {
        var names: [String: Int] = [:]
        /// One expression per line, equal to zero.
        var statements: [Expression] = []

        init(_ input: String) throws(AoCError) {
            for words in input.linesOfWords { statements.append(try statement(words)) }
        }

        private mutating func statement(_ words: [Substring]) throws(AoCError) -> Expression {
            var expression = Expression()
            let place = try location(words[0])
            if words.count == 4, words[1] == "is", words[2] == "at" {
                (expression.x, expression.y) = try Self.pair(words[3])
                try expression.add(-1, place)
            } else if words.count == 5, words[1] == "is", words[3] == "from" {
                (expression.x, expression.y) = try Self.pair(words[2])
                try expression.add(1, location(words[4]))
                try expression.add(-1, place)
            } else if words.count == 6, words[1] == "is", words[2] == "between", words[4] == "and" {
                try expression.add(1, location(words[3]))
                try expression.add(1, location(words[5]))
                try expression.add(-2, place)
            } else {
                throw .malformed("not a statement: \(words.joined(separator: " "))")
            }
            return expression
        }

        private mutating func location(_ name: Substring) throws(AoCError) -> Int {
            guard name.utf8.allSatisfy({ UInt8(ascii: "A")...UInt8(ascii: "Z") ~= $0 }) else {
                throw .malformed("not a location: \(name)")
            }
            let name = String(name)
            if let number = names[name] { return number }
            names[name] = names.count
            return names.count - 1
        }

        private static func pair(_ word: Substring) throws(AoCError) -> (Fraction, Fraction) {
            let numbers = word.utf8.split(separator: UInt8(ascii: ","), omittingEmptySubsequences: false)
            guard numbers.count == 2, let x = Int(Substring(numbers[0])), let y = Int(Substring(numbers[1]))
            else { throw .malformed("not a pair of integers: \(word)") }
            return (Fraction(x), Fraction(y))
        }
    }

    private struct Term {
        let location: Int
        var coefficient: Fraction
    }

    /// The point `(x, y)` plus a multiple of each location in `terms`: both axes share the
    /// coefficients. No location appears twice and no coefficient is zero.
    private struct Expression {
        var terms: [Term] = []
        var x: Fraction = 0
        var y: Fraction = 0

        mutating func add(_ coefficient: Fraction, _ location: Int) throws(AoCError) {
            guard let i = terms.firstIndex(where: { $0.location == location }) else {
                return terms.append(Term(location: location, coefficient: coefficient))
            }
            terms[i].coefficient = try terms[i].coefficient + coefficient
            if terms[i].coefficient == 0 { terms.remove(at: i) }
        }

        /// Replaces a location in `terms` with its definition.
        mutating func replace(_ location: Int, with definition: Expression) throws(AoCError) {
            guard let i = terms.firstIndex(where: { $0.location == location }) else { return }
            let factor = terms.remove(at: i).coefficient
            for term in definition.terms { try add(term.coefficient * factor, term.location) }
            x = try x + definition.x * factor
            y = try y + definition.y * factor
        }

        /// The definition of the pivot's location that makes this expression zero.
        func solved(for pivot: Term) throws(AoCError) -> Expression {
            let factor = try pivot.coefficient.negatedReciprocal()
            var definition = Expression(x: try x * factor, y: try y * factor)
            for term in terms where term.location != pivot.location {
                try definition.add(term.coefficient * factor, term.location)
            }
            return definition
        }
    }

    /// An exact fraction in lowest terms with a positive denominator. Overflow is an error.
    private struct Fraction: Equatable, ExpressibleByIntegerLiteral {
        private let numerator: Int
        private let denominator: Int

        init(_ integer: Int) { (numerator, denominator) = (integer, 1) }
        init(integerLiteral integer: Int) { self.init(integer) }

        /// The denominator must be positive.
        private init(_ numerator: Int, over denominator: Int) {
            // Magnitudes, as `abs(Int.min)` would trap. The divisor is at most `denominator`.
            var (divisor, rest) = (denominator.magnitude, numerator.magnitude)
            while rest != 0 { (divisor, rest) = (rest, divisor % rest) }
            self.numerator = numerator / Int(divisor)
            self.denominator = denominator / Int(divisor)
        }

        var integer: Int? { denominator == 1 ? numerator : nil }
        var isUnit: Bool { denominator == 1 && numerator.magnitude == 1 }

        /// -1 divided by this fraction, which must not be zero.
        func negatedReciprocal() throws(AoCError) -> Fraction {
            numerator < 0
                ? Fraction(denominator, over: try 0.subtracting(numerator))
                : Fraction(-denominator, over: numerator)
        }

        static func + (a: Fraction, b: Fraction) throws(AoCError) -> Fraction {
            // Over the least common denominator, which overflows later than the product.
            let scale = Fraction(a.denominator, over: b.denominator)
            return Fraction(
                try a.numerator.multiplied(by: scale.denominator)
                    .adding(b.numerator.multiplied(by: scale.numerator)),
                over: try a.denominator.multiplied(by: scale.denominator))
        }

        static func * (a: Fraction, b: Fraction) throws(AoCError) -> Fraction {
            // Reduced crosswise first, so that only a result beyond Int overflows.
            let (p, q) = (
                Fraction(a.numerator, over: b.denominator), Fraction(b.numerator, over: a.denominator)
            )
            return Fraction(
                try p.numerator.multiplied(by: q.numerator),
                over: try p.denominator.multiplied(by: q.denominator))
        }
    }
}
