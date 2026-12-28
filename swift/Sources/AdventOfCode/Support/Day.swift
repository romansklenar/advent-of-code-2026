/// One implementation of a part: "naive", "reference" or "best".
public struct Version: Sendable {
    public let name: String
    public let solve: @Sendable (String) throws -> String

    public init<Answer: CustomStringConvertible & SendableMetatype>(
        _ name: String, _ solve: @escaping @Sendable (String) throws -> Answer
    ) {
        self.name = name
        self.solve = { try solve($0).description }
    }

    /// The answer, or the kind of error.
    public func outcome(_ input: String) -> Outcome {
        do {
            return .answer(try solve(input))
        } catch let error as AoCError {
            return .failure(error.kind)
        } catch {
            return .failure("foreign error: \(error)")
        }
    }
}

public enum Outcome: Equatable, Sendable {
    case answer(String)
    case failure(String)

    static let unsupported = Outcome.failure(AoCError.unsupported("").kind)
}

/// A puzzle part with its versions; the naive one is the oracle for the others.
public struct Part: Sendable {
    public let naive: Version?
    /// What `solve` runs and the "same algorithm" benchmark measures.
    public let reference: Version
    public let best: Version?

    public init<Answer: CustomStringConvertible & SendableMetatype>(
        naive: (@Sendable (String) throws -> Answer)? = nil,
        reference: @escaping @Sendable (String) throws -> Answer,
        best: (@Sendable (String) throws -> Answer)? = nil
    ) {
        self.naive = naive.map { Version("naive", $0) }
        self.reference = Version("reference", reference)
        self.best = best.map { Version("best", $0) }
    }

    public var versions: [Version] { [naive, reference, best].compactMap { $0 } }

    /// Every version's outcome on `input`. A naive version may refuse an input that would take it
    /// too long (`unsupported`); it is then left out. No other version may abstain.
    public func outcomes(_ input: String) -> [(name: String, outcome: Outcome)] {
        versions.compactMap { version in
            let outcome = version.outcome(input)
            if version.name == naive?.name && outcome == .unsupported { return nil }
            return (version.name, outcome)
        }
    }
}

/// A day: its number, its parts and the example (`NN.txt`, or `NN-P.txt`) that benchmarks use when
/// the real input is missing.
public struct Day: Sendable {
    public let number: Int
    public let parts: [Part]
    public let examples: [Int]

    public init(_ number: Int, parts: [Part], examples: [Int] = [0, 0]) {
        self.number = number
        self.parts = parts
        self.examples = examples
    }

    /// The real input, else the part's example (CI has no real inputs).
    public func benchInput(part: Int) -> String {
        Data.input(day: number) ?? Data.example(day: number, examples[part - 1])
    }
}
