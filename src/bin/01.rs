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

pub fn part_one(input: &str) -> Option<u64> {
    let ids = parse_ids(input)?;
    let max_id = *ids.iter().max()?;

    let top = if max_id < DENSE_LIMIT {
        let mut counts = vec![0u32; max_id as usize + 1];
        for &id in &ids {
            counts[id as usize] += 1;
        }
        top_three((0u64..).zip(counts))?
    } else {
        let mut counts: HashMap<u64, u32> = HashMap::new();
        for &id in &ids {
            *counts.entry(id).or_default() += 1;
        }
        let mut pairs: Vec<(u64, u32)> = counts.into_iter().collect();
        pairs.sort_unstable();
        top_three(pairs.into_iter())?
    };

    let product = top.iter().try_fold(1u64, |acc, &id| acc.checked_mul(id));
    Some(product.expect("product of the three most common IDs overflows u64"))
}

pub fn part_two(_input: &str) -> Option<u64> {
    None
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_part_one() {
        let result = part_one(&advent_of_code::template::read_file("examples", DAY));
        assert_eq!(result, Some(186276));
    }

    #[test]
    fn test_part_one_sparse_ids() {
        // IDs above DENSE_LIMIT take the hash map path; a tie for third place keeps the smaller ID.
        let input = "100000\n100000\n100000\n7\n7\n300000\n200000\n";
        assert_eq!(part_one(input), Some(100_000 * 7 * 200_000));
    }

    #[test]
    fn test_part_one_needs_three_ids() {
        assert_eq!(part_one("5\n5\n6\n"), None);
        assert_eq!(part_one("5\nx\n6\n7\n"), None);
        assert_eq!(part_one("5\n6 7\n8\n"), None);
    }

    #[test]
    fn test_part_two() {
        let result = part_two(&advent_of_code::template::read_file("examples", DAY));
        assert_eq!(result, None);
    }
}
