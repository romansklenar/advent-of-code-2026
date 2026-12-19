//! Regression test: every solution must still produce the answer that adventofcode.com accepted,
//! both the reference `part_one` / `part_two` and the `best::` variant of each part.
//!
//! Answers live in `data/answers.txt` (`day part answer` per line; the answer is the rest of
//! the line, so it may contain spaces) and inputs in `data/inputs/`.
//! Both are derived from the private puzzle input and gitignored, so the check is skipped when
//! they are missing (e.g. in CI). Run with `cargo test --test answers` (part of `cargo test`).
//!
//! `harness = false` (see Cargo.toml): this file has its own `main`, so the solutions' own
//! `#[cfg(test)]` modules, included below via `include_solution!`, are not compiled and run a
//! second time.

use std::collections::HashMap;
use std::fmt::Display;

/// `days!(day01 = "../src/bin/01.rs", …; best = reference: day02 = …; part one only: day12 = …)`:
/// includes every listed solution as a module and generates `solve`, which finds the day by
/// the module name (`dayNN` for day `NN`) and runs one variant of one part. The first list holds
/// days with both parts and a separate best variant (`best::part_one_best`,
/// `best::part_two_best`); days whose best variant is the reference go after `best = reference:`;
/// the last day of the event has only part one (`part_one` and `best::part_one_best`), so it
/// goes after `part one only:`.
/// Adding a day means adding one entry. (The path has to be spelled out: `#[path]` takes only
/// a plain literal, see `include_solution!` in `src/lib.rs`.)
macro_rules! days {
    (
        $($module:ident = $path:literal),* $(,)?;
        best = reference: $($same:ident = $same_path:literal),* $(,)?;
        part one only: $($last:ident = $last_path:literal),* $(,)?
    ) => {
        $(advent_of_code::include_solution!($module = $path);)*
        $(advent_of_code::include_solution!($same = $same_path);)*
        $(advent_of_code::include_solution!($last = $last_path);)*

        /// The parts a listed day has; `None` if the day is not listed.
        fn parts(day: &str) -> Option<&'static [&'static str]> {
            $(
                if stringify!($module).strip_prefix("day") == Some(day) {
                    return Some(&["1", "2"]);
                }
            )*
            $(
                if stringify!($same).strip_prefix("day") == Some(day) {
                    return Some(&["1", "2"]);
                }
            )*
            $(
                if stringify!($last).strip_prefix("day") == Some(day) {
                    return Some(&["1"]);
                }
            )*
            None
        }

        /// Runs one part of one day on its real input (the day and part are known, see
        /// [`parts`]): the reference `part_one` / `part_two`, or with `best` the best variant;
        /// `None` when the day's best variant is the reference itself.
        fn solve(day: &str, part: &str, best: bool, input: &str) -> Option<String> {
            $(
                if stringify!($module).strip_prefix("day") == Some(day) {
                    return Some(match (part, best) {
                        ("1", false) => render($module::part_one(input)),
                        ("1", true) => render($module::best::part_one_best(input)),
                        (_, false) => render($module::part_two(input)),
                        (_, true) => render($module::best::part_two_best(input)),
                    });
                }
            )*
            $(
                if stringify!($same).strip_prefix("day") == Some(day) {
                    return (!best).then(|| if part == "1" {
                        render($same::part_one(input))
                    } else {
                        render($same::part_two(input))
                    });
                }
            )*
            $(
                if stringify!($last).strip_prefix("day") == Some(day) {
                    return Some(if best {
                        render($last::best::part_one_best(input))
                    } else {
                        render($last::part_one(input))
                    });
                }
            )*
            unreachable!("day {day} is not listed")
        }
    };
}

days!(
    day01 = "../src/bin/01.rs",
    day03 = "../src/bin/03.rs",
    day04 = "../src/bin/04.rs",
    day05 = "../src/bin/05.rs",
    day06 = "../src/bin/06.rs",
    day07 = "../src/bin/07.rs",
    day08 = "../src/bin/08.rs",
    day10 = "../src/bin/10.rs",
    day11 = "../src/bin/11.rs";
    best = reference:
    day02 = "../src/bin/02.rs",
    day09 = "../src/bin/09.rs";
    part one only:
    day12 = "../src/bin/12.rs",
);

fn render<T: Display>(answer: Option<T>) -> String {
    answer.map_or_else(|| "None".to_string(), |value| value.to_string())
}

/// `day part answer`: the answer is the rest of the line (trimmed), so it may contain spaces.
fn parse_line(line: &str) -> Option<(&str, &str, &str)> {
    let mut fields = line.trim().splitn(3, ' ');
    let (day, part) = (fields.next()?, fields.next()?);
    let answer = fields.next()?.trim();
    (!day.is_empty() && !part.is_empty() && !answer.is_empty()).then_some((day, part, answer))
}

/// Self-check of [`parse_line`] (`harness = false`, so `#[test]` functions would not run).
fn check_parse_line() {
    assert_eq!(
        parse_line("07 1 10185,13797"),
        Some(("07", "1", "10185,13797"))
    );
    assert_eq!(
        parse_line("06 2 two words \r"),
        Some(("06", "2", "two words"))
    );
    assert_eq!(parse_line("06 2"), None);
    assert_eq!(parse_line("06 2  "), None);
}

fn main() {
    check_parse_line();
    let Ok(answers) = std::fs::read_to_string("data/answers.txt") else {
        println!("answers: data/answers.txt not found, skipped");
        return;
    };
    let (mut checked, mut skipped, mut failed) = ([0, 0], 0, Vec::new());
    // Each day's input is read once, for both parts (`None`: missing).
    let mut inputs: HashMap<&str, Option<String>> = HashMap::new();
    for line in answers
        .lines()
        .filter(|l| !l.trim().is_empty() && !l.starts_with('#'))
    {
        let Some((day, part, expected)) = parse_line(line) else {
            failed.push(format!("malformed line in data/answers.txt: {line:?}"));
            continue;
        };
        // Unknown days and parts are reported before looking for an input, so a typo is not
        // counted as "skipped (no input)".
        match parts(day) {
            None => {
                failed.push(format!(
                    "day {day} part {part}: day not listed in `days!` in tests/answers.rs"
                ));
                continue;
            }
            Some(known) if !known.contains(&part) => {
                failed.push(format!(
                    "day {day} part {part}: day {day} has no part {part}"
                ));
                continue;
            }
            Some(_) => {}
        }
        let input = inputs
            .entry(day)
            .or_insert_with(|| std::fs::read_to_string(format!("data/inputs/{day}.txt")).ok());
        let Some(input) = input else {
            skipped += 1;
            continue;
        };
        // Both variants of the part: the reference and the best one (if it is separate).
        for (variant, best) in [("reference", false), ("best", true)] {
            let Some(actual) = solve(day, part, best, input) else {
                continue; // best = reference: already checked
            };
            if actual == expected {
                checked[usize::from(best)] += 1;
            } else {
                failed.push(format!(
                    "day {day} part {part} ({variant}): expected {expected}, got {actual}"
                ));
            }
        }
    }
    println!(
        "answers: {} correct (reference), {} correct (best), {skipped} skipped (no input), {} wrong",
        checked[0],
        checked[1],
        failed.len()
    );
    if !failed.is_empty() {
        for failure in &failed {
            eprintln!("  {failure}");
        }
        std::process::exit(1);
    }
}
