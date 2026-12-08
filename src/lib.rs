pub mod template;

// Use this file to add helper functions and additional modules.

pub mod fx;
pub mod rng;

/// Input for the criterion benchmarks (`benches/dayNN.rs`): the real input
/// `data/inputs/NN.txt` (gitignored), or the example when it is missing or empty, e.g. in CI.
/// `example_part` picks `data/examples/NN-P.txt` instead of `data/examples/NN.txt`, for days
/// whose second example is the only one that fits a benchmark. Paths are relative to the
/// working directory, which `cargo bench` sets to the package root.
pub fn bench_input(day: u8, example_part: Option<u8>) -> String {
    let example = match example_part {
        Some(part) => format!("data/examples/{day:02}-{part}.txt"),
        None => format!("data/examples/{day:02}.txt"),
    };
    std::fs::read_to_string(format!("data/inputs/{day:02}.txt"))
        .ok()
        .filter(|text| !text.trim().is_empty())
        .unwrap_or_else(|| {
            std::fs::read_to_string(&example).unwrap_or_else(|e| panic!("{example}: {e}"))
        })
}
