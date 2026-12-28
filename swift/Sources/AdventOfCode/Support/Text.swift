/// Splitting the input into words. Works on bytes, as finding the edges of every `Character` is several
/// times slower; every byte up to the space counts as whitespace, so also the `\r` of a `\r\n`.
extension String {
    var words: [Substring] { self[...].words }

    /// The words of every line that is not blank.
    var linesOfWords: [[Substring]] {
        utf8.split(separator: UInt8(ascii: "\n")).map { Substring($0).words }.filter { !$0.isEmpty }
    }
}

extension Substring {
    var words: [Substring] { utf8.split { $0 <= UInt8(ascii: " ") }.map { Substring($0) } }
}
