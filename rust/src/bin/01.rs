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
