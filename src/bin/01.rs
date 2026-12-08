//! Day 1: Dusty Shed. Algorithm, optimisations and measurements: `docs/day01.md`.

use std::collections::HashMap;

advent_of_code::solution!(1);

/// IDs below this bound are counted in a flat array instead of a hash map.
const DENSE_LIMIT: u64 = 1 << 16;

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

/// Returns the three least frequent IDs from `(id, count)` pairs given in ascending ID order.
/// Mirror image of [`top_three`]: ties keep the smaller ID, because a later entry only wins
/// with a strictly lower count. Pairs with count 0 must be filtered out by the caller.
fn bottom_three(pairs: impl Iterator<Item = (u64, u32)>) -> Option<[u64; 3]> {
    let mut best = [(0u64, u32::MAX); 3];
    for (id, count) in pairs {
        if count < best[2].1 {
            best[2] = (id, count);
            if best[2].1 < best[1].1 {
                best.swap(1, 2);
                if best[1].1 < best[0].1 {
                    best.swap(0, 1);
                }
            }
        }
    }
    (best[2].1 < u32::MAX).then(|| best.map(|(id, _)| id))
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
        let mut counts: HashMap<u64, u32> = HashMap::new();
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

/// Multiplies the three selected IDs; an overflow is a bug in our assumptions, so it panics.
fn product(ids: [u64; 3]) -> u64 {
    let product = ids.iter().try_fold(1u64, |acc, &id| acc.checked_mul(id));
    product.expect("product of the three selected IDs overflows u64")
}

/// First straightforward version of part one, kept as a reference for tests and the benchmark:
/// count with a `HashMap`, sort by count (descending), then by ID (ascending), multiply the
/// first three. Reads lines like [`parse_ids`]: digits with spaces or tabs around them.
pub fn part_one_naive(input: &str) -> Option<u64> {
    let mut counts: HashMap<u64, u32> = HashMap::new();
    for line in input.lines() {
        let line = line.trim_matches([' ', '\t', '\r']);
        if line.is_empty() {
            continue;
        }
        if !line.bytes().all(|b| b.is_ascii_digit()) {
            return None; // `str::parse` would also accept a leading `+`
        }
        *counts.entry(line.parse().ok()?).or_default() += 1;
    }
    let mut pairs: Vec<(u64, u32)> = counts.into_iter().collect();
    pairs.sort_unstable_by_key(|&(id, count)| (std::cmp::Reverse(count), id));
    match pairs.as_slice() {
        [(a, _), (b, _), (c, _), ..] => Some(product([*a, *b, *c])),
        _ => None,
    }
}

pub fn part_one(input: &str) -> Option<u64> {
    let ids = parse_ids(input)?;
    top_three(count_ids(&ids)).map(product)
}

/// First straightforward version of part two, kept as a reference for tests and the benchmark.
/// Deliberately independent of the optimised code: `lines()` + `str::parse` + `HashMap` + sort.
pub fn part_two_naive(input: &str) -> Option<u64> {
    let mut counts: HashMap<u64, u32> = HashMap::new();
    for line in input.lines() {
        let line = line.trim();
        if !line.is_empty() {
            *counts.entry(line.parse().ok()?).or_default() += 1;
        }
    }
    let mut pairs: Vec<(u32, u64)> = counts.into_iter().map(|(id, count)| (count, id)).collect();
    pairs.sort_unstable(); // by count, then by ID
    match pairs.as_slice() {
        [(_, a), (_, b), (_, c), ..] => Some(product([*a, *b, *c])),
        _ => None,
    }
}

/// Rejected attempt: sort the IDs, then count runs of equal values (no counting array).
pub fn part_two_sorted(input: &str) -> Option<u64> {
    let mut ids = parse_ids(input)?;
    ids.sort_unstable();
    let runs = ids
        .chunk_by(|a, b| a == b)
        .map(|run| (run[0], run.len() as u32));
    bottom_three(runs).map(product)
}

pub fn part_two(input: &str) -> Option<u64> {
    let ids = parse_ids(input)?;
    bottom_three(count_ids(&ids)).map(product)
}

#[cfg(test)]
mod tests {
    use super::*;

    type Solver = fn(&str) -> Option<u64>;

    /// Both part-one implementations, so every test checks each of them.
    const PART_ONE: [(&str, Solver); 2] = [("naive", part_one_naive), ("optimised", part_one)];

    #[test]
    fn test_part_one() {
        let input = advent_of_code::template::read_file("examples", DAY);
        for (name, solve) in PART_ONE {
            assert_eq!(solve(&input), Some(186276), "{name}");
        }
    }

    #[test]
    fn test_part_one_sparse_ids() {
        // IDs above DENSE_LIMIT take the hash map path; a tie for third place keeps the smaller ID.
        let input = "100000\n100000\n100000\n7\n7\n300000\n200000\n";
        for (name, solve) in PART_ONE {
            assert_eq!(solve(input), Some(100_000 * 7 * 200_000), "{name}");
        }
    }

    #[test]
    fn test_part_one_needs_three_ids() {
        for (name, solve) in PART_ONE {
            assert_eq!(solve("5\n5\n6\n"), None, "{name}");
            assert_eq!(solve("5\nx\n6\n7\n"), None, "{name}");
            assert_eq!(solve("5\n6 7\n8\n"), None, "{name}");
            assert_eq!(solve("+5\n6\n7\n"), None, "{name}");
            assert_eq!(solve(""), None, "{name}");
            // Spaces, tabs, CRLF and blank lines are fine.
            assert_eq!(solve(" 5\t\r\n\n6 \r\n7"), Some(5 * 6 * 7), "{name}");
        }
    }

    /// All part-two implementations, so every test checks each of them.
    const PART_TWO: [(&str, Solver); 3] = [
        ("naive", part_two_naive),
        ("sorted", part_two_sorted),
        ("optimised", part_two),
    ];

    #[test]
    fn test_part_two() {
        let input = advent_of_code::template::read_file("examples", DAY);
        for (name, solve) in PART_TWO {
            // 55 (1x), 45 (2x), 78 (3x); IDs that never occur must not count as "least common".
            assert_eq!(solve(&input), Some(55 * 45 * 78), "{name}");
        }
    }

    #[test]
    fn test_part_two_ties_and_small_inputs() {
        for (name, solve) in PART_TWO {
            // Exactly three distinct IDs.
            assert_eq!(solve("9\n9\n4\n2\n2\n2\n"), Some(9 * 4 * 2), "{name}");
            // Tie for third place (5 and 8 both twice): the smaller ID wins.
            assert_eq!(
                solve("8\n8\n2\n5\n5\n3\n3\n3\n7\n"),
                Some(2 * 7 * 5),
                "{name}"
            );
            // Sparse IDs (hash map path): 200000, 300000, 400000 tie for second and third place.
            let sparse = "400000\n300000\n300000\n100000\n7\n7\n7\n200000\n200000\n400000\n";
            assert_eq!(solve(sparse), Some(100_000 * 200_000 * 300_000), "{name}");
            // Fewer than three distinct IDs, or nothing at all.
            assert_eq!(solve("5\n5\n6\n"), None, "{name}");
            assert_eq!(solve(""), None, "{name}");
        }
    }

    #[test]
    fn test_part_two_rejects_bad_input() {
        assert_eq!(part_two("5\nx\n6\n7\n"), None);
        assert_eq!(part_two("5\n6 7\n8\n9\n"), None);
    }

    /// Small deterministic pseudo-random generator (LCG), so the tests need no `rand` crate.
    fn lcg(state: &mut u64) -> u64 {
        *state = state
            .wrapping_mul(6364136223846793005)
            .wrapping_add(1442695040888963407);
        *state >> 33
    }

    #[test]
    fn test_optimised_matches_naive_on_generated_inputs() {
        let mut state = 2026;
        for round in 0..300 {
            // Small ranges force many ties; big ones take the hash map path.
            let (base, range) = match round % 3 {
                0 => (1, 8),
                1 => (100, 900),
                _ => (60_000, 20_000),
            };
            let lines = 3 + lcg(&mut state) % 200;
            let input: String = (0..lines)
                .map(|_| format!("{}\n", base + lcg(&mut state) % range))
                .collect();
            let expected = part_two_naive(&input);
            assert_eq!(part_two(&input), expected, "{input}");
            assert_eq!(part_two_sorted(&input), expected, "{input}");
            assert_eq!(part_one(&input), part_one_naive(&input), "{input}");
        }
    }
}
