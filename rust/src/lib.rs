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

/// Compiles a solution file `src/bin/NN.rs` as the module `$module`, for the benchmarks
/// (`benches/dayNN.rs`) and `tests/answers.rs`: solutions live in binaries, which other crates
/// cannot import, so the file is included by `#[path]` instead. `main`, `DAY` and helpers that
/// only the solution's own tests use are unused there, hence the `allow`; only what a bench or
/// the answers test calls has to be `pub`.
///
/// The path is resolved relative to the directory of the file that invokes the macro (not
/// this file), so from `benches/` and `tests/` it is `"../src/bin/NN.rs"`. It must be a plain
/// string literal: rustc rejects `#[path = concat!(…)]` ("malformed `path` attribute input"),
/// and `include!` instead of `#[path]` fails on the solution's inner `//!` doc comment.
///
/// ```ignore
/// advent_of_code::include_solution!(day01 = "../src/bin/01.rs");
/// ```
#[macro_export]
macro_rules! include_solution {
    ($module:ident = $path:literal) => {
        #[path = $path]
        #[allow(dead_code, unused_imports)]
        mod $module;
    };
}

/// Benchmarks each listed function of a solution module on the same argument:
/// `bench_fns!(group, &input, day01::part_one, day01::part_two)` is short for
/// `group.bench_function("part_one", |b| b.iter(|| day01::part_one(black_box(&input))))` and so
/// on. The benchmark ID is the function name. `black_box` keeps the compiler from optimising
/// the work away.
#[macro_export]
macro_rules! bench_fns {
    ($group:expr, $arg:expr, $($module:ident :: $function:ident),+ $(,)?) => {
        $(
            $group.bench_function(stringify!($function), |b| {
                b.iter(|| $module::$function(::std::hint::black_box($arg)))
            });
        )+
    };
}
