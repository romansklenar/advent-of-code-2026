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
pub fn part_one_naive(input: &str) -> Option<u64> {
    let mut position = 0; // red
    let mut total = 0;
    for letter in input.chars().filter(|c| !c.is_whitespace()) {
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

pub fn part_two(_input: &str) -> Option<u64> {
    None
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
    fn test_distance_table() {
        assert_eq!(DISTANCE[0], [6, 1, 2, 3, 4, 5]); // from red
        assert_eq!(DISTANCE[5], [1, 2, 3, 4, 5, 6]); // from violet
    }

    #[test]
    fn test_part_two() {
        let result = part_two(&advent_of_code::template::read_file("examples", DAY));
        assert_eq!(result, None);
    }
}
