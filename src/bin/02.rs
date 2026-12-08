//! Day 2: Fulminating Farmland. Algorithm, optimisations and measurements: `docs/day02.md`.

advent_of_code::solution!(2);

/// Number of waypoint colours; waypoints repeat `r o y g b v r o y …`.
const COLORS: usize = 6;
/// Marker for bytes that are not a colour letter.
const INVALID: u8 = u8::MAX;

/// Maps an input byte to its colour index (r=0 … v=5), or `INVALID`.
const COLOR_INDEX: [u8; 256] = {
    let mut table = [INVALID; 256];
    let letters = *b"roygbv";
    let mut i = 0;
    while i < COLORS {
        table[letters[i] as usize] = i as u8;
        i += 1;
    }
    table
};

/// `DISTANCE[from][to]`: steps to the next waypoint of colour `to`, standing on colour `from`.
/// Same colour means a full lap of 6, otherwise the forward gap 1..=5.
const DISTANCE: [[u8; COLORS]; COLORS] = {
    let mut table = [[0; COLORS]; COLORS];
    let mut from = 0;
    while from < COLORS {
        let mut to = 0;
        while to < COLORS {
            table[from][to] = ((to + COLORS - from - 1) % COLORS + 1) as u8;
            to += 1;
        }
        from += 1;
    }
    table
};

/// Straightforward version: `match` per letter and `%` per step. Kept for tests and benchmarks.
/// Skips ASCII whitespace only, exactly like the optimised version.
pub fn part_one_naive(input: &str) -> Option<u64> {
    let mut position = 0; // red
    let mut total = 0;
    for letter in input.chars().filter(|c| !c.is_ascii_whitespace()) {
        let target = match letter {
            'r' => 0,
            'o' => 1,
            'y' => 2,
            'g' => 3,
            'b' => 4,
            'v' => 5,
            _ => return None,
        };
        let gap = (target + 6 - position) % 6;
        total += if gap == 0 { 6 } else { gap };
        position = target;
    }
    Some(total)
}

/// Optimised version: two compile-time lookup tables, no branches or division per step.
pub fn part_one(input: &str) -> Option<u64> {
    let mut position = 0usize; // red
    let mut total = 0u64;
    for &byte in input.as_bytes() {
        let target = COLOR_INDEX[byte as usize];
        if target == INVALID {
            if byte.is_ascii_whitespace() {
                continue;
            }
            return None;
        }
        total += u64::from(DISTANCE[position][target as usize]);
        position = target as usize;
    }
    Some(total)
}

/// Parses the program into colour indices (r=0 … v=5), skipping whitespace like part one.
fn parse_colors(input: &str) -> Option<Vec<usize>> {
    input
        .bytes()
        .filter(|byte| !byte.is_ascii_whitespace())
        .map(|byte| match COLOR_INDEX[byte as usize] {
            INVALID => None,
            color => Some(color as usize),
        })
        .collect()
}

/// Counts how many instructions of each colour the program has; `None` on an unknown letter.
pub fn color_counts(input: &str) -> Option<[u64; COLORS]> {
    let mut counts = [0u64; COLORS];
    for &byte in input.as_bytes() {
        let color = COLOR_INDEX[byte as usize];
        if color == INVALID {
            if byte.is_ascii_whitespace() {
                continue;
            }
            return None;
        }
        counts[color as usize] += 1;
    }
    Some(counts)
}

/// Straightforward version: literally simulates the greedy rule. Before every move it scans all
/// remaining instructions for the one that travels furthest and removes it. O(n²).
pub fn part_two_naive(input: &str) -> Option<u64> {
    let mut remaining = parse_colors(input)?;
    let mut position = 0; // red
    let mut total = 0;
    while !remaining.is_empty() {
        // Different colours are at different distances, so ties only occur between equal
        // colours, and then it does not matter which one is taken.
        let best = (0..remaining.len())
            .max_by_key(|&i| DISTANCE[position][remaining[i]])
            .unwrap();
        let target = remaining.swap_remove(best);
        total += u64::from(DISTANCE[position][target]);
        position = target;
    }
    Some(total)
}

/// Intermediate version: the same greedy simulation, but over a histogram of colours. Each step
/// tries the at most six colours from the furthest (the current one, distance 6) backwards. O(6n).
pub fn part_two_counts(input: &str) -> Option<u64> {
    let mut counts = color_counts(input)?;
    let mut left: u64 = counts.iter().sum();
    let mut position = 0; // red
    let mut total = 0;
    while left > 0 {
        // Going backwards from `position` gives distances 6, 5, 4, … (see `DISTANCE`).
        let target = (0..COLORS)
            .map(|back| (position + COLORS - back) % COLORS)
            .find(|&color| counts[color] > 0)
            .unwrap();
        counts[target] -= 1;
        left -= 1;
        total += u64::from(DISTANCE[position][target]);
        position = target;
    }
    Some(total)
}

/// Closed formula over a histogram (the final `part_two` replaces the histogram by a bit mask).
/// Greedy uses up the current colour (6 each), then steps back to the nearest colour that is
/// left, so it walks r → v → b → g → y → o once and never wraps past red. Every instruction costs 6 except the backward gaps, which add up to the
/// distance from red back to the last colour visited: `6 − c` for the smallest non-red colour
/// index `c` in the program. Answer: `6·n − (6 − c)`, or `6·n` with only red instructions.
pub fn part_two_histogram(input: &str) -> Option<u64> {
    let counts = color_counts(input)?;
    let total: u64 = counts.iter().sum();
    let gap = (1..COLORS)
        .find(|&color| counts[color] > 0)
        .map_or(0, |color| COLORS - color);
    Some(COLORS as u64 * total - gap as u64)
}

/// Optimised version: the closed formula of `part_two_histogram` only needs the number of
/// instructions and *which* colours occur, so one pass collects a 6-bit mask instead of a
/// histogram. The smallest non-red colour is the lowest set bit above red (`trailing_zeros`).
pub fn part_two(input: &str) -> Option<u64> {
    let mut seen = 0u32;
    let mut total = 0u64;
    for &byte in input.as_bytes() {
        let color = COLOR_INDEX[byte as usize];
        if color == INVALID {
            if byte.is_ascii_whitespace() {
                continue;
            }
            return None;
        }
        seen |= 1 << color;
        total += 1;
    }
    let non_red = seen >> 1;
    let gap = if non_red == 0 {
        0
    } else {
        COLORS as u64 - 1 - u64::from(non_red.trailing_zeros())
    };
    Some(COLORS as u64 * total - gap)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_part_one() {
        let result = part_one(&advent_of_code::template::read_file("examples", DAY));
        assert_eq!(result, Some(16));
    }

    #[test]
    fn test_part_one_more_examples() {
        for (program, expected) in [("roygbv", 11), ("vbgyor", 30), ("vvvvvv", 35), ("", 0)] {
            assert_eq!(part_one(program), Some(expected), "program {program:?}");
            assert_eq!(
                part_one_naive(program),
                Some(expected),
                "naive, program {program:?}"
            );
        }
    }

    #[test]
    fn test_part_one_rejects_unknown_letters() {
        assert_eq!(part_one("rox"), None);
        assert_eq!(part_one_naive("rox"), None);
    }

    #[test]
    fn test_whitespace_matches_naive() {
        // Only ASCII whitespace is skipped (in both versions and both parts); a vertical tab or
        // a no-break space is an invalid letter, although `char::is_whitespace` accepts both.
        for (program, expected) in [
            (" r\to\r\ny\x0c\n", Some(6 + 1 + 1)),
            ("r\x0bo", None),
            ("r\u{a0}o", None),
            ("r\u{2003}o", None),
        ] {
            assert_eq!(part_one(program), expected, "{program:?}");
            assert_eq!(part_one_naive(program), expected, "naive, {program:?}");
            assert_eq!(
                part_two(program).is_some(),
                expected.is_some(),
                "{program:?}"
            );
            assert_eq!(
                part_two_naive(program).is_some(),
                expected.is_some(),
                "{program:?}"
            );
        }
    }

    #[test]
    fn test_distance_table() {
        assert_eq!(DISTANCE[0], [6, 1, 2, 3, 4, 5]); // from red
        assert_eq!(DISTANCE[5], [1, 2, 3, 4, 5, 6]); // from violet
    }

    /// All three part-two versions must give `expected`.
    fn assert_part_two(program: &str, expected: Option<u64>) {
        assert_eq!(part_two(program), expected, "program {program:?}");
        assert_eq!(
            part_two_counts(program),
            expected,
            "counts, program {program:?}"
        );
        assert_eq!(
            part_two_naive(program),
            expected,
            "naive, program {program:?}"
        );
    }

    #[test]
    fn test_part_two() {
        let input = advent_of_code::template::read_file_part("examples", DAY, 2);
        assert_part_two(&input, Some(32));
    }

    #[test]
    fn test_part_two_more_examples() {
        for (program, expected) in [
            ("vrvbvg", 33),
            ("groovyyoyo", 55),
            ("roygbvroygbvroygbv", 103),
        ] {
            assert_part_two(program, Some(expected));
        }
    }

    #[test]
    fn test_part_two_edge_cases() {
        assert_part_two("", Some(0));
        assert_part_two(" \n", Some(0));
        assert_part_two("rrr", Some(18)); // only red: a full lap each
        assert_part_two("o", Some(1)); // must step forward from red to orange
        assert_part_two("v", Some(5));
        assert_part_two("vvv", Some(5 + 6 + 6));
        assert_part_two("rv\nr", Some(6 + 6 + 5)); // whitespace in the middle is skipped
        assert_part_two("rox", None);
        assert_part_two("R", None); // upper case is not a colour
    }

    #[test]
    fn test_part_two_matches_naive_on_all_short_programs() {
        // Every program of length 0..=6 over the six colours (55 987 programs).
        let letters = b"roygbv";
        let mut program = Vec::new();
        for length in 0..=6u32 {
            for mut code in 0..6usize.pow(length) {
                program.clear();
                for _ in 0..length {
                    program.push(letters[code % 6]);
                    code /= 6;
                }
                let program = std::str::from_utf8(&program).unwrap();
                let expected = part_two_naive(program);
                assert_eq!(part_two(program), expected, "program {program:?}");
                assert_eq!(part_two_histogram(program), expected, "program {program:?}");
                assert_eq!(part_two_counts(program), expected, "program {program:?}");
            }
        }
    }

    #[test]
    fn test_part_two_matches_naive_on_long_program() {
        // Deterministic pseudo-random program (linear congruential generator), 2 000 letters.
        let mut state: u32 = 12_345;
        let program: String = (0..2_000)
            .map(|_| {
                state = state.wrapping_mul(1_103_515_245).wrapping_add(12_345);
                b"roygbv"[(state >> 16) as usize % 6] as char
            })
            .collect();
        let expected = part_two_naive(&program);
        assert_eq!(part_two(&program), expected);
        assert_eq!(part_two_histogram(&program), expected);
        assert_eq!(part_two_counts(&program), expected);
    }

    #[test]
    fn test_color_counts() {
        assert_eq!(color_counts("rybryb\n"), Some([2, 0, 2, 0, 2, 0]));
        assert_eq!(color_counts("r?"), None);
    }
}
