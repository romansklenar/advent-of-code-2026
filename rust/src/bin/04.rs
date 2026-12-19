//! Day 4: Perilous Pier. Algorithm and measurements: `docs/day04.md`.
//!
//! Both parts use the shared reference algorithm (`../docs/algorithms.md`): try the periods
//! p = 1, 2, … and check each one residue class by residue class.

advent_of_code::solution!(4);

/// The barcodes: words separated by any whitespace (blank lines and `\r\n` need no care). A
/// character other than the six colours `roygbv` and `?` is malformed (`None`).
fn barcodes(input: &str) -> Option<Vec<&[u8]>> {
    input
        .split_whitespace()
        .map(|word| {
            let barcode = word.as_bytes();
            barcode
                .iter()
                .all(|c| b"roygbv?".contains(c))
                .then_some(barcode)
        })
        .collect()
}

/// Does period `p` fit, i.e. does every residue class `i mod p` hold at most one known colour
/// (`?` matches anything)? Walks one class at a time (`offset`, `offset + p`, …) and stops at the
/// first conflict, which a wrong `p` usually hits within the first classes.
fn fits_by_class(barcode: &[u8], p: usize) -> bool {
    (0..p).all(|offset| {
        let mut first = None; // the class's first known colour
        barcode[offset..]
            .iter()
            .step_by(p)
            .all(|&c| c == b'?' || *first.get_or_insert(c) == c)
    })
}

/// The shortest instruction list for one barcode: the smallest fitting period. The barcode's own
/// length always fits. O(n · answer) in the worst case.
fn period(barcode: &[u8]) -> usize {
    (1..barcode.len())
        .find(|&p| fits_by_class(barcode, p))
        .unwrap_or(barcode.len())
}

/// The sum of the shortest periods of the barcodes (an empty input sums to 0).
pub fn part_one(input: &str) -> Option<u64> {
    let total = barcodes(input)?.iter().map(|b| period(b) as u64).sum();
    Some(total)
}

/// The shortest period of all barcodes joined into one; `None` without any barcode.
pub fn part_two(input: &str) -> Option<u64> {
    let joined = barcodes(input)?.concat();
    if joined.is_empty() {
        return None;
    }
    Some(period(&joined) as u64)
}

/// Straightforward period, kept as the test oracle: for p = 1, 2, … walk the barcode once,
/// remembering the first known colour of each class `i % p` in a scratch array. Each class is
/// compared with its first *known* colour, not its first position (which may be a `?`).
fn period_naive(barcode: &[u8]) -> usize {
    (1..)
        .find(|&p| {
            let mut first = vec![None; p];
            barcode
                .iter()
                .enumerate()
                .all(|(i, &c)| c == b'?' || *first[i % p].get_or_insert(c) == c)
        })
        .expect("the barcode's length always fits")
}

pub fn part_one_naive(input: &str) -> Option<u64> {
    let total = barcodes(input)?
        .iter()
        .map(|b| period_naive(b) as u64)
        .sum();
    Some(total)
}

pub fn part_two_naive(input: &str) -> Option<u64> {
    let joined = barcodes(input)?.concat();
    (!joined.is_empty()).then(|| period_naive(&joined) as u64)
}

#[cfg(test)]
mod tests {
    use super::*;
    use advent_of_code::rng::XorShift;

    /// Deterministic pseudo-random barcode. `colours` limits the alphabet (fewer colours = fewer
    /// conflicts), `unknown` is the chance of `?` in percent.
    fn barcode(rng: &mut XorShift, len: usize, colours: usize, unknown: usize) -> String {
        (0..len)
            .map(|_| {
                if rng.below(100) < unknown {
                    '?'
                } else {
                    b"roygbv"[rng.below(colours)] as char
                }
            })
            .collect()
    }

    #[test]
    fn test_part_one() {
        let input = advent_of_code::template::read_file("examples", DAY);
        assert_eq!(part_one(&input), Some(16));
        assert_eq!(part_one_naive(&input), Some(16));
    }

    #[test]
    fn test_part_two() {
        let input = advent_of_code::template::read_file_part("examples", DAY, 2);
        assert_eq!(part_two_naive(&input), Some(16));
        assert_eq!(part_two(&input), Some(16));
        // Part one of the same file: the lines as separate barcodes.
        assert_eq!(part_one(&input), part_one_naive(&input));
    }

    #[test]
    fn test_period_examples() {
        for (barcode, expected) in [
            ("rgbrgbrgbr", 3),
            ("?rv", 2),
            ("o??v???y", 5),
            ("??bg?v??", 4),
            ("??b?????", 1),
            ("???", 1),
            ("r", 1),
            // Neighbours never conflict, but r and g in the same class for p = 1 do.
            ("r?g", 3),
            ("rr", 1),
            ("rg", 2),
        ] {
            assert_eq!(period(barcode.as_bytes()), expected, "{barcode}");
            assert_eq!(period_naive(barcode.as_bytes()), expected, "{barcode}");
        }
    }

    #[test]
    fn test_input_shape() {
        // An empty sum is 0; part two has no barcode to look at.
        for input in ["", "\n\n", " \r\n"] {
            assert_eq!(part_one(input), Some(0), "{input:?}");
            assert_eq!(part_one_naive(input), Some(0), "{input:?}");
            assert_eq!(part_two(input), None, "{input:?}");
            assert_eq!(part_two_naive(input), None, "{input:?}");
        }
        // Any whitespace separates barcodes.
        assert_eq!(part_one("rg\r\n?rv\r\n"), Some(4));
        assert_eq!(part_one("rg ?rv"), Some(4));
        assert_eq!(part_one("rg\n\n?rv"), Some(4));
        // Unknown colours.
        for bad in ["rx?", "rgb\nR", "r-g"] {
            for solve in [part_one, part_one_naive, part_two, part_two_naive] {
                assert_eq!(solve(bad), None, "{bad:?}");
            }
        }
    }

    #[test]
    fn test_part_two_edge_cases() {
        for (input, expected) in [
            ("???\n??", 1), // all illegible
            ("rr\nr\n?r", 1),
            ("rg\nrg\nr", 2), // the period runs across line breaks
            ("r?\n?g", 2),    // only distance 3 conflicts: p = 1 fails, p = 2 works
            ("rg\r\nrg\r\n", 2),
        ] {
            assert_eq!(part_two(input), Some(expected), "{input:?}");
            assert_eq!(part_two_naive(input), Some(expected), "{input:?}");
        }
        // Only the first and the last position are known (distance 99): every divisor of 99
        // fails and 2 is the answer.
        assert_eq!(part_two(&format!("r{}g", "?".repeat(98))), Some(2));
        assert_eq!(part_two(&"rgbyov?".repeat(30)), Some(7));
    }

    #[test]
    fn test_reference_matches_naive_on_generated_barcodes() {
        let mut rng = XorShift(4);
        let (mut document, mut short_document) = (String::new(), String::new());
        for len in 1..=100 {
            for colours in [1, 2, 3, 6] {
                for unknown in [0, 30, 70, 95] {
                    let barcode = barcode(&mut rng, len, colours, unknown);
                    let bytes = barcode.as_bytes();
                    assert_eq!(period(bytes), period_naive(bytes), "{barcode}");
                    document += &barcode;
                    document.push('\n');
                    if len <= 12 {
                        short_document += &barcode;
                        short_document.push('\n');
                    }
                }
            }
        }
        assert_eq!(part_one(&document), part_one_naive(&document));
        // Part two is O(n · answer) on random text: the short barcodes only, for test speed.
        assert_eq!(part_two(&short_document), part_two_naive(&short_document));
    }

    /// A document whose single barcode repeats a random base of `period` colours, with `?` in
    /// `unknown` percent of positions, cut into lines of 1–8 characters.
    fn periodic_document(rng: &mut XorShift, len: usize, period: usize, unknown: usize) -> String {
        let base = barcode(rng, period, 6, 0).into_bytes();
        let mut text = String::new();
        let (mut line, mut line_len) = (0, 1 + rng.below(8));
        for i in 0..len {
            text.push(if rng.below(100) < unknown {
                '?'
            } else {
                base[i % period] as char
            });
            line += 1;
            if line == line_len || i + 1 == len {
                text.push('\n');
                (line, line_len) = (0, 1 + rng.below(8));
            }
        }
        text
    }

    #[test]
    fn test_part_two_matches_naive_on_periodic_documents() {
        let mut rng = XorShift(2026);
        for len in [1, 7, 64, 200, 1000] {
            for unknown in [0, 50, 90, 99] {
                for period in [1, 3, 10, 37] {
                    let text = periodic_document(&mut rng, len, period, unknown);
                    let expected = part_two_naive(&text);
                    assert!(expected.unwrap() <= period as u64, "{text}");
                    assert_eq!(part_two(&text), expected, "{text}");
                }
            }
        }
    }
}
