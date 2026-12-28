#if canImport(Darwin)
    import Darwin
#elseif canImport(Glibc)
    import Glibc
#endif

/// The puzzle data every language shares (`../data`). Plain C file calls instead of Foundation,
/// whose loading would dominate the start-up of a small program.
public enum Data {
    /// `AOC_DATA`, else `data/` of this repository, found from this source file's location. Stops
    /// the program when there are no examples there, so that a wrong path cannot silently skip the
    /// accepted-answers checks.
    public static let directory: String = {
        var directory = #filePath.split(separator: "/").dropLast(5).map { "/" + $0 }.joined() + "/data"
        if let override = getenv("AOC_DATA") { directory = String(cString: override) }
        guard access(directory + "/examples", R_OK) == 0 else {
            fatalError("no data directory at \(directory); set AOC_DATA")
        }
        return directory
    }()

    /// The real input, or nil when it is missing or blank (inputs are gitignored).
    public static func input(day: Int) -> String? {
        guard let text = read("inputs/\(twoDigits(day)).txt") else { return nil }
        return text.utf8.allSatisfy { $0 <= UInt8(ascii: " ") } ? nil : text
    }

    /// `examples/NN.txt`, or `NN-P.txt` for an extra example. They are committed, so a missing one is
    /// a bug.
    public static func example(day: Int, _ extra: Int = 0) -> String {
        let name = twoDigits(day) + (extra > 0 ? "-\(extra)" : "")
        guard let text = read("examples/\(name).txt") else { fatalError("no example \(name).txt") }
        return text
    }

    /// The accepted answer from `answers.txt` (`NN P answer`), or nil when there is none.
    public static func acceptedAnswer(day: Int, part: Int) -> String? {
        for line in (read("answers.txt") ?? "").split(whereSeparator: \.isNewline) {
            let fields = line.split(separator: " ", maxSplits: 2)
            if fields.count == 3, Int(fields[0]) == day, Int(fields[1]) == part { return String(fields[2]) }
        }
        return nil
    }

    private static func twoDigits(_ number: Int) -> String { number < 10 ? "0\(number)" : "\(number)" }

    private static func read(_ path: String) -> String? {
        guard let file = fopen(directory + "/" + path, "rb") else { return nil }
        defer { fclose(file) }
        var bytes: [UInt8] = []
        var buffer = [UInt8](repeating: 0, count: 1 << 16)
        while case let count = fread(&buffer, 1, buffer.count, file), count > 0 {
            bytes += buffer[..<count]
        }
        return String(decoding: bytes, as: UTF8.self)
    }
}
