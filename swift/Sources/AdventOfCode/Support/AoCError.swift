/// Why a part has no result. Every solution throws one of these; it never traps on an input and
/// never returns a silently wrong value.
public enum AoCError: Error, Equatable {
    /// The input is well-formed but has no answer (e.g. fewer than three distinct IDs on day 1).
    case noAnswer
    /// The input is malformed.
    case malformed(String)
    /// A well-formed input this solution does not handle: a value beyond `Int`, a shape outside the
    /// day's model, or a search that would take too much time or memory.
    case unsupported(String)

    public static let overflow = AoCError.unsupported("a value beyond Int")

    /// The kind without its message: versions of a part must agree on the kind only.
    public var kind: String {
        switch self {
        case .noAnswer: "no answer"
        case .malformed: "malformed input"
        case .unsupported: "unsupported input"
        }
    }
}

/// Swift's `+`, `-` and `*` trap on overflow, which would kill the process. Where a value read from
/// the input can overflow, use these: they throw `AoCError.overflow` instead.
extension Int {
    @inline(__always)
    func adding(_ other: Int) throws(AoCError) -> Int {
        let (value, overflow) = addingReportingOverflow(other)
        if overflow { throw .overflow }
        return value
    }

    @inline(__always)
    func subtracting(_ other: Int) throws(AoCError) -> Int {
        let (value, overflow) = subtractingReportingOverflow(other)
        if overflow { throw .overflow }
        return value
    }

    @inline(__always)
    func multiplied(by other: Int) throws(AoCError) -> Int {
        let (value, overflow) = multipliedReportingOverflow(by: other)
        if overflow { throw .overflow }
        return value
    }
}
