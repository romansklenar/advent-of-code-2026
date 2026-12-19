//! Day 1: Dusty Shed. Algorithm and measurements: `docs/day01.md`.
//!
//! Both parts use the shared reference algorithm (`../docs/algorithms.md`): count the IDs in the
//! default `HashMap`, then one pass over the counts keeps the best three by `(count, id)`.

use std::cmp::Ordering;
use std::collections::HashMap;

advent_of_code::solution!(1);

/// How often each ID occurs. IDs are integers separated by any whitespace (several on a line
/// and blank lines are fine); a word that is not an `i64` is malformed (`None`).
fn tally(input: &str) -> Option<HashMap<i64, u64>> {
    let mut counts = HashMap::new();
    for word in input.split_whitespace() {
        *counts.entry(word.parse().ok()?).or_insert(0) += 1;
    }
    Some(counts)
}

/// A ranking order on `(id, count)` pairs: `Less` when `a` ranks before `b`.
type Order = fn(&(i64, u64), &(i64, u64)) -> Ordering;

/// Most frequent first; equal counts: the smaller ID first.
fn most_common(a: &(i64, u64), b: &(i64, u64)) -> Ordering {
    b.1.cmp(&a.1).then(a.0.cmp(&b.0))
}

/// Least frequent first; equal counts: the smaller ID first.
fn least_common(a: &(i64, u64), b: &(i64, u64)) -> Ordering {
    a.1.cmp(&b.1).then(a.0.cmp(&b.0))
}

/// Multiplies the IDs of the first three ranked pairs; `None` with fewer than three distinct
/// IDs or when the product overflows.
fn product(ranked: &[(i64, u64)]) -> Option<i64> {
    if ranked.len() < 3 {
        return None;
    }
    ranked[..3]
        .iter()
        .try_fold(1i64, |product, &(id, _)| product.checked_mul(id))
}

/// One pass over the counts that keeps only the three best pairs: most pairs are rejected by one
/// comparison with the third best; a better one is added, and the four are sorted and cut back
/// to three. O(k) for k distinct IDs, and the result does not depend on the map's order.
fn product_of_best(input: &str, before: Order) -> Option<i64> {
    let mut best: Vec<(i64, u64)> = Vec::with_capacity(4);
    for pair in tally(input)? {
        if best.len() == 3 && before(&pair, &best[2]) != Ordering::Less {
            continue; // not better than the third best
        }
        best.push(pair);
        best.sort_by(before);
        best.truncate(3);
    }
    product(&best)
}

/// The first straightforward version, kept as the test oracle: count, sort every pair, take three.
fn naive(input: &str, before: Order) -> Option<i64> {
    let mut pairs: Vec<(i64, u64)> = tally(input)?.into_iter().collect();
    pairs.sort_by(before);
    product(&pairs)
}

pub fn part_one(input: &str) -> Option<i64> {
    product_of_best(input, most_common)
}

pub fn part_one_naive(input: &str) -> Option<i64> {
    naive(input, most_common)
}

pub fn part_two(input: &str) -> Option<i64> {
    product_of_best(input, least_common)
}

pub fn part_two_naive(input: &str) -> Option<i64> {
    naive(input, least_common)
}

/// The fastest version, for the "best per language" benchmark (`docs/day01.md`, "Best
/// variant"): a byte parser for one unsigned ID per line, counts in a flat array for small IDs
/// (FxHash map above [`best::DENSE_LIMIT`]), and a fixed three-slot selection. Restored from the
/// optimised solution before the reference rewrite (commit `90e72ff`).
pub mod best {
    use advent_of_code::fx::FxHashMap;

    /// IDs below this bound are counted in a flat array instead of a hash map.
    pub const DENSE_LIMIT: u64 = 1 << 16;

    /// Parses one unsigned ID per line in a single pass over the bytes.
    /// Spaces and tabs around a number and blank lines are allowed; anything else
    /// (a second number on a line, a non-digit, an overflow) returns `None`.
    pub fn parse_ids(input: &str) -> Option<Vec<u64>> {
        let mut ids = Vec::with_capacity(input.len() / 4);
        let mut current: Option<u64> = None;
        let mut line_done = false; // a number on this line was followed by a space or tab
        for &byte in input.as_bytes() {
            match byte {
                b'0'..=b'9' if !line_done => {
                    let digit = u64::from(byte - b'0');
                    current = Some(current.unwrap_or(0).checked_mul(10)?.checked_add(digit)?);
                }
                b' ' | b'\t' => line_done = current.is_some(),
                b'\n' | b'\r' => {
                    ids.extend(current.take());
                    line_done = false;
                }
                _ => return None,
            }
        }
        ids.extend(current);
        Some(ids)
    }

    /// Returns the three most frequent IDs from `(id, count)` pairs given in ascending ID order.
    /// Ties keep the smaller ID, because a later entry only wins with a strictly higher count.
    fn top_three(pairs: impl Iterator<Item = (u64, u32)>) -> Option<[u64; 3]> {
        let mut best = [(0u64, 0u32); 3];
        for (id, count) in pairs {
            if count > best[2].1 {
                best[2] = (id, count);
                if best[2].1 > best[1].1 {
                    best.swap(1, 2);
                    if best[1].1 > best[0].1 {
                        best.swap(0, 1);
                    }
                }
            }
        }
        (best[2].1 > 0).then(|| best.map(|(id, _)| id))
    }

    /// Returns the three least frequent IDs from `(id, count)` pairs given in ascending ID order:
    /// [`top_three`] on the mirrored counts `u32::MAX - count`, so a lower count ranks higher and
    /// ties still keep the smaller ID. Pairs with count 0 must be filtered out by the caller.
    fn bottom_three(pairs: impl Iterator<Item = (u64, u32)>) -> Option<[u64; 3]> {
        top_three(pairs.map(|(id, count)| (id, u32::MAX - count)))
    }

    /// Counts how often each ID occurs. Returns `(id, count)` pairs with `count > 0`
    /// in ascending ID order, so both selections can break ties by the smaller ID.
    fn count_ids(ids: &[u64]) -> impl Iterator<Item = (u64, u32)> {
        let max_id = ids.iter().copied().max().unwrap_or(0);
        // Exactly one of the two vectors is non-empty; an empty `Vec` does not allocate.
        let (dense, sparse) = if max_id < DENSE_LIMIT {
            let mut counts = vec![0u32; max_id as usize + 1];
            for &id in ids {
                counts[id as usize] += 1;
            }
            (counts, Vec::new())
        } else {
            let mut counts: FxHashMap<u64, u32> = FxHashMap::default();
            for &id in ids {
                *counts.entry(id).or_default() += 1;
            }
            let mut pairs: Vec<(u64, u32)> = counts.into_iter().collect();
            pairs.sort_unstable();
            (Vec::new(), pairs)
        };
        (0u64..)
            .zip(dense)
            .chain(sparse)
            .filter(|&(_, count)| count > 0)
    }

    /// Multiplies the three selected IDs; `None` when the product overflows (the reference
    /// returns `None` too, so both variants agree on such input).
    fn product(ids: [u64; 3]) -> Option<u64> {
        ids.iter().try_fold(1u64, |acc, &id| acc.checked_mul(id))
    }

    pub fn part_one_best(input: &str) -> Option<u64> {
        let ids = parse_ids(input)?;
        top_three(count_ids(&ids)).and_then(product)
    }

    pub fn part_two_best(input: &str) -> Option<u64> {
        let ids = parse_ids(input)?;
        bottom_three(count_ids(&ids)).and_then(product)
    }

    #[cfg(test)]
    mod tests {
        use super::*;

        #[test]
        fn test_examples() {
            let input = advent_of_code::template::read_file("examples", super::super::DAY);
            assert_eq!(part_one_best(&input), Some(186276));
            assert_eq!(part_two_best(&input), Some(55 * 45 * 78));
        }

        #[test]
        fn test_sparse_ids_and_ties() {
            // IDs above DENSE_LIMIT take the hash map path; a tie for third place keeps the
            // smaller ID.
            let input = "100000\n100000\n100000\n7\n7\n300000\n200000\n";
            assert_eq!(part_one_best(input), Some(100_000 * 7 * 200_000));
            let sparse = "400000\n300000\n300000\n100000\n7\n7\n7\n200000\n200000\n400000\n";
            assert_eq!(part_two_best(sparse), Some(100_000 * 200_000 * 300_000));
            assert_eq!(
                part_two_best("8\n8\n2\n5\n5\n3\n3\n3\n7\n"),
                Some(2 * 7 * 5)
            );
        }

        #[test]
        fn test_rejects_bad_input() {
            for solve in [part_one_best, part_two_best] {
                assert_eq!(solve("5\n5\n6\n"), None);
                assert_eq!(solve("5\nx\n6\n7\n"), None);
                assert_eq!(solve("5\n6 7\n8\n9\n"), None);
                assert_eq!(solve("+5\n6\n7\n"), None);
                assert_eq!(solve(""), None);
                assert_eq!(solve("4611686018427387904\n2\n3"), None);
                // Spaces, tabs, CRLF and blank lines are fine.
                assert_eq!(solve(" 5\t\r\n\n6 \r\n7"), Some(5 * 6 * 7));
            }
        }

        /// One unsigned ID per line, the input shape both variants accept: they must agree.
        #[test]
        fn test_best_matches_naive_on_generated_inputs() {
            let mut rng = advent_of_code::rng::XorShift(2026);
            for round in 0..300 {
                let (base, range) = match round % 3 {
                    0 => (1, 8),
                    1 => (100, 900),
                    _ => (60_000, 20_000),
                };
                let lines = 3 + rng.below(200);
                let input: String = (0..lines)
                    .map(|_| format!("{}\n", base + rng.below(range)))
                    .collect();
                // `u64` here, `i64` in the reference: convert before comparing.
                let widen = |answer: Option<u64>| answer.and_then(|v| i64::try_from(v).ok());
                assert_eq!(
                    widen(part_one_best(&input)),
                    super::super::part_one_naive(&input),
                    "{input}"
                );
                assert_eq!(
                    widen(part_two_best(&input)),
                    super::super::part_two_naive(&input),
                    "{input}"
                );
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    type Solver = fn(&str) -> Option<i64>;

    /// Both versions of each part, so every test checks all of them.
    const PART_ONE: [(&str, Solver); 2] = [("naive", part_one_naive), ("reference", part_one)];
    const PART_TWO: [(&str, Solver); 2] = [("naive", part_two_naive), ("reference", part_two)];

    #[test]
    fn test_part_one() {
        let input = advent_of_code::template::read_file("examples", DAY);
        for (name, solve) in PART_ONE {
            assert_eq!(solve(&input), Some(186276), "{name}");
        }
    }

    #[test]
    fn test_part_two() {
        let input = advent_of_code::template::read_file("examples", DAY);
        for (name, solve) in PART_TWO {
            // 55 (1x), 45 (2x), 78 (3x); IDs that never occur must not count as "least common".
            assert_eq!(solve(&input), Some(55 * 45 * 78), "{name}");
        }
    }

    #[test]
    fn test_ties_take_the_smaller_id() {
        for (name, solve) in PART_ONE {
            // A tie for third place keeps the smaller ID.
            let input = "100000\n100000\n100000\n7\n7\n300000\n200000\n";
            assert_eq!(solve(input), Some(100_000 * 7 * 200_000), "{name}");
            assert_eq!(solve("5 4 3 2 1"), Some(6), "{name}");
        }
        for (name, solve) in PART_TWO {
            assert_eq!(solve("9\n9\n4\n2\n2\n2\n"), Some(9 * 4 * 2), "{name}");
            // Tie for third place (5 and 8 both twice): the smaller ID wins.
            let input = "8\n8\n2\n5\n5\n3\n3\n3\n7\n";
            assert_eq!(solve(input), Some(2 * 7 * 5), "{name}");
            assert_eq!(solve("5 4 3 2 1"), Some(6), "{name}");
        }
    }

    #[test]
    fn test_no_answer_malformed_and_overflow() {
        for (name, solve) in PART_ONE.into_iter().chain(PART_TWO) {
            // Fewer than three distinct IDs.
            assert_eq!(solve("5\n5\n6\n"), None, "{name}");
            assert_eq!(solve(""), None, "{name}");
            // A word that is not an integer.
            assert_eq!(solve("5\nx\n6\n7\n"), None, "{name}");
            // The product does not fit an `i64`.
            assert_eq!(solve("4611686018427387904 2 3"), None, "{name}");
            // Any whitespace separates IDs; negative IDs are integers too.
            assert_eq!(solve(" 5\t\r\n\n6 7\r\n"), Some(5 * 6 * 7), "{name}");
            assert_eq!(solve("-1 2 3"), Some(-6), "{name}");
        }
    }

    #[test]
    fn test_reference_matches_naive_on_generated_inputs() {
        let mut rng = advent_of_code::rng::XorShift(2026);
        for round in 0..300 {
            // Small ranges force many ties.
            let (base, range) = match round % 3 {
                0 => (1, 8),
                1 => (100, 900),
                _ => (60_000, 20_000),
            };
            let lines = 3 + rng.below(200);
            let input: String = (0..lines)
                .map(|_| format!("{}\n", base + rng.below(range)))
                .collect();
            assert_eq!(part_one(&input), part_one_naive(&input), "{input}");
            assert_eq!(part_two(&input), part_two_naive(&input), "{input}");
        }
    }
}
