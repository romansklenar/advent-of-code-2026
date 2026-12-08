//! Day 5: Rhythmic Factory. Algorithm, optimisations and measurements: `docs/day05.md`.

use std::collections::HashSet;

advent_of_code::solution!(5);

/// One microwave button.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Button {
    /// `[A]`: append the digits of A (replaces a displayed 0).
    Append(String),
    /// `[*A]`
    Multiply(u128),
    /// `[/A]`: integer division, rounded down.
    Divide(u128),
    /// `[A->B]`: replace every occurrence of A in the decimal digits with B.
    Replace(String, String),
    /// `[oct]`: the octal digits, read as a decimal number.
    Octal,
    /// `[bksp]`: drop the last digit.
    Backspace,
}

pub fn parse_buttons(input: &str) -> Option<Vec<Button>> {
    input
        .split_whitespace()
        .map(|token| {
            let inner = token.strip_prefix('[')?.strip_suffix(']')?;
            let is_number = |s: &str| !s.is_empty() && s.bytes().all(|b| b.is_ascii_digit());
            Some(match inner {
                "oct" => Button::Octal,
                "bksp" => Button::Backspace,
                _ if inner.starts_with('*') => Button::Multiply(inner[1..].parse().ok()?),
                _ if inner.starts_with('/') => Button::Divide(inner[1..].parse().ok()?),
                _ if inner.contains("->") => {
                    let (from, to) = inner.split_once("->")?;
                    if !is_number(from) || !is_number(to) {
                        return None;
                    }
                    Button::Replace(from.into(), to.into())
                }
                _ if is_number(inner) => Button::Append(inner.into()),
                _ => return None,
            })
        })
        .collect()
}

/// The display after pressing `button`, or `None` if the result would not fit (or divide by 0).
pub fn press(value: u128, button: &Button) -> Option<u128> {
    match button {
        Button::Append(digits) if value == 0 => digits.parse().ok(),
        Button::Append(digits) => format!("{value}{digits}").parse().ok(),
        Button::Multiply(factor) => value.checked_mul(*factor),
        Button::Divide(divisor) => value.checked_div(*divisor),
        Button::Replace(from, to) => value.to_string().replace(from.as_str(), to).parse().ok(),
        Button::Octal => format!("{value:o}").parse().ok(),
        Button::Backspace => Some(value / 10),
    }
}

/// All values reachable with at most `presses` presses from 0 (breadth-first, level by level).
/// Part of the naive version.
pub fn reachable(buttons: &[Button], presses: usize) -> HashSet<u128> {
    let mut seen = HashSet::from([0]);
    let mut frontier = vec![0];
    for _ in 0..presses {
        let mut next = Vec::new();
        for &value in &frontier {
            for button in buttons {
                if let Some(new) = press(value, button)
                    && seen.insert(new)
                {
                    next.push(new);
                }
            }
        }
        frontier = next;
    }
    seen
}

/// Straightforward version: string-based buttons on `u128`, std `HashSet` breadth-first search.
pub fn part_one_naive(input: &str) -> Option<u64> {
    let buttons = parse_buttons(input)?;
    u64::try_from(reachable(&buttons, 3).iter().sum::<u128>()).ok()
}

// ---------------------------------------------------------------------------------------------
// Optimised version: arithmetic on `u64`, no strings and no hashing for small values.
// ---------------------------------------------------------------------------------------------

/// A button preparsed for arithmetic, so pressing it needs no strings.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Op {
    /// `[A]`: `value * scale + number`, where `scale = 10^len(A)` keeps leading zeros of A.
    Append {
        number: u64,
        scale: u64,
    },
    Multiply(u64),
    /// Never 0: `[/0]` never produces a value, so the parser drops it.
    Divide(u64),
    /// `[A->B]` on the decimal digits (one digit per byte, most significant first).
    Replace {
        from: Vec<u8>,
        to: Vec<u8>,
    },
    Octal,
    Backspace,
}

/// Parses the buttons straight into [`Op`]s. `None` for an unknown button or a number that does
/// not fit in `u64` (an `[A]` with 20+ digits would overflow every non-zero display anyway).
pub fn parse_ops(input: &str) -> Option<Vec<Op>> {
    let is_number = |s: &str| !s.is_empty() && s.bytes().all(|b| b.is_ascii_digit());
    let digits = |s: &str| s.bytes().map(|b| b - b'0').collect();
    // Every button takes at least 4 bytes ("[9] "), so this never reallocates.
    let mut ops = Vec::with_capacity(input.len() / 4 + 1);
    for token in input.split_whitespace() {
        let inner = token.strip_prefix('[')?.strip_suffix(']')?;
        ops.push(match inner {
            "oct" => Op::Octal,
            "bksp" => Op::Backspace,
            _ if inner.starts_with('*') => Op::Multiply(inner[1..].parse().ok()?),
            _ if inner.starts_with('/') => match inner[1..].parse::<u128>().ok()? {
                0 => continue,
                // Any `u64` divided by more than `u64::MAX` is 0, the same as multiplying by 0.
                divisor => u64::try_from(divisor).map_or(Op::Multiply(0), Op::Divide),
            },
            _ if inner.contains("->") => {
                let (from, to) = inner.split_once("->")?;
                if !is_number(from) || !is_number(to) {
                    return None;
                }
                Op::Replace {
                    from: digits(from),
                    to: digits(to),
                }
            }
            _ if is_number(inner) => Op::Append {
                number: inner.parse().ok()?,
                scale: 10u64.checked_pow(u32::try_from(inner.len()).ok()?)?,
            },
            _ => return None,
        });
    }
    Some(ops)
}

/// Replaces every non-overlapping occurrence of `from` in the decimal digits of `value` by `to`,
/// left to right like `str::replace`; leading zeros of the result disappear (10 with 1->0 is 0).
/// `None` if the result does not fit in `u64`.
pub fn replace_digits(value: u64, from: &[u8], to: &[u8]) -> Option<u64> {
    // Decimal digits into a stack buffer, filled from the end (u64 has at most 20 digits).
    let mut buf = [0u8; 20];
    let mut start = buf.len();
    let mut rest = value;
    loop {
        start -= 1;
        buf[start] = (rest % 10) as u8;
        rest /= 10;
        if rest == 0 {
            break; // 0 still gets its single digit 0
        }
    }
    let digits = &buf[start..];
    let push = |acc: u64, digit: u8| acc.checked_mul(10)?.checked_add(u64::from(digit));
    let mut result = 0u64;
    let mut i = 0;
    while i < digits.len() {
        if digits[i..].starts_with(from) {
            for &digit in to {
                result = push(result, digit)?;
            }
            i += from.len();
        } else {
            result = push(result, digits[i])?;
            i += 1;
        }
    }
    Some(result)
}

/// The octal digits of `value` read as a decimal number (123 -> "173" -> 173).
/// Takes 3 bits at a time; `None` if the result does not fit in `u64`.
pub fn octal_as_decimal(mut value: u64) -> Option<u64> {
    let mut result = 0u64;
    let mut place = 1u64;
    while value != 0 {
        result = result.checked_add((value & 7).checked_mul(place)?)?;
        value >>= 3;
        if value != 0 {
            // A higher, non-zero-prefixed octal digit follows, so its place value must fit.
            place = place.checked_mul(10)?;
        }
    }
    Some(result)
}

/// The display after pressing `op`. `None` means the value does not fit in `u64`.
pub fn apply(value: u64, op: &Op) -> Option<u64> {
    match *op {
        Op::Append { number, .. } if value == 0 => Some(number),
        Op::Append { number, scale } => value.checked_mul(scale)?.checked_add(number),
        Op::Multiply(factor) => value.checked_mul(factor),
        Op::Divide(divisor) => Some(value / divisor),
        Op::Replace { ref from, ref to } => replace_digits(value, from, to),
        Op::Octal => octal_as_decimal(value),
        Op::Backspace => Some(value / 10),
    }
}

/// Minimal Fx-style hasher (as in rustc's `FxHashMap`): one rotate, xor and multiply per `u64`.
/// Much cheaper than the default SipHash, which is built to resist hash-flooding attacks
/// (not a concern for our own numbers).
#[derive(Default)]
pub struct FxHasher(u64);

impl std::hash::Hasher for FxHasher {
    fn finish(&self) -> u64 {
        self.0
    }
    fn write(&mut self, bytes: &[u8]) {
        for &byte in bytes {
            self.write_u64(u64::from(byte));
        }
    }
    fn write_u64(&mut self, n: u64) {
        self.0 = (self.0.rotate_left(5) ^ n).wrapping_mul(0x517c_c1b7_2722_0a95);
    }
}

pub type FxHashSet<T> = HashSet<T, std::hash::BuildHasherDefault<FxHasher>>;

/// Set of seen values: a bitmap for values below [`Seen::SMALL`], an Fx hash set above.
/// Small values (all of them in our input, max 999) cost one bit test, no hashing at all.
pub struct Seen {
    small: Vec<u64>,
    large: FxHashSet<u64>,
}

impl Seen {
    pub const SMALL: u64 = 1 << 12;

    pub fn new() -> Self {
        Self {
            small: vec![0; (Self::SMALL / 64) as usize],
            large: FxHashSet::default(),
        }
    }

    /// Adds `value`; `true` if it was not there yet (like `HashSet::insert`).
    pub fn insert(&mut self, value: u64) -> bool {
        if value < Self::SMALL {
            let (word, bit) = ((value / 64) as usize, 1 << (value % 64));
            let new = self.small[word] & bit == 0;
            self.small[word] |= bit;
            new
        } else {
            self.large.insert(value)
        }
    }
}

impl Default for Seen {
    fn default() -> Self {
        Self::new()
    }
}

/// Breadth-first search like the naive version, with any "seen" set given as
/// `insert(value) -> newly inserted` (so the benchmark can compare sets). Each new value is
/// summed as soon as it is first seen, and the two level buffers are reused.
/// `None` if some value does not fit in `u64`.
pub fn sum_reachable_with(
    ops: &[Op],
    presses: usize,
    mut insert: impl FnMut(u64) -> bool,
) -> Option<u64> {
    insert(0);
    let mut sum = 0u64;
    let mut frontier = vec![0];
    let mut next = Vec::new();
    for _ in 0..presses {
        next.clear();
        // Upper bound for the next level: one allocation instead of growing step by step.
        next.reserve(frontier.len() * ops.len());
        for &value in &frontier {
            for op in ops {
                let new = apply(value, op)?;
                if insert(new) {
                    sum = sum.checked_add(new)?;
                    next.push(new);
                }
            }
        }
        std::mem::swap(&mut frontier, &mut next);
    }
    Some(sum)
}

/// Sum of all distinct values reachable with at most `presses` presses (bitmap + Fx set).
pub fn sum_reachable(ops: &[Op], presses: usize) -> Option<u64> {
    let mut seen = Seen::new();
    sum_reachable_with(ops, presses, |value| seen.insert(value))
}

pub fn part_one(input: &str) -> Option<u64> {
    sum_reachable(&parse_ops(input)?, 3)
}

pub fn part_two(_input: &str) -> Option<u64> {
    None
}

#[cfg(test)]
mod tests {
    use super::*;

    /// Buttons for the cross-checks: every kind, multi-digit patterns, leading zeros, `[/0]`.
    const POOL: [&str; 24] = [
        "[0]",
        "[1]",
        "[9]",
        "[05]",
        "[12]",
        "[*0]",
        "[*2]",
        "[*9]",
        "[*11]",
        "[/1]",
        "[/2]",
        "[/7]",
        "[/0]",
        "[0->8]",
        "[1->9]",
        "[1->0]",
        "[0->7]",
        "[12->3]",
        "[9->45]",
        "[11->0]",
        "[00->1]",
        "[oct]",
        "[bksp]",
        "[/99999999999999999999999]",
    ];

    /// Tiny xorshift generator: deterministic "random" numbers without a `rand` dependency.
    fn xorshift(state: &mut u64) -> u64 {
        *state ^= *state << 13;
        *state ^= *state >> 7;
        *state ^= *state << 17;
        *state
    }

    #[test]
    fn test_part_one() {
        let input = advent_of_code::template::read_file("examples", DAY);
        assert_eq!(part_one(&input), Some(4268));
        assert_eq!(part_one_naive(&input), Some(4268));
    }

    #[test]
    fn test_optimised_matches_naive_on_random_buttons() {
        let mut state = 0x2026_1205;
        for _ in 0..500 {
            let count = 1 + xorshift(&mut state) as usize % 8;
            let input = (0..count)
                .map(|_| POOL[xorshift(&mut state) as usize % POOL.len()])
                .collect::<Vec<_>>()
                .join(" ");
            assert_eq!(part_one(&input), part_one_naive(&input), "buttons: {input}");
        }
        let all = POOL.join(" ");
        assert_eq!(part_one(&all), part_one_naive(&all));
        // More presses reach larger values (beyond the bitmap, so the Fx set is used too).
        let buttons = parse_buttons(&all).unwrap();
        let ops = parse_ops(&all).unwrap();
        let naive = u64::try_from(reachable(&buttons, 4).iter().sum::<u128>()).ok();
        assert_eq!(sum_reachable(&ops, 4), naive);
    }

    #[test]
    fn test_apply_matches_press() {
        for token in POOL {
            let button = &parse_buttons(token).unwrap()[0];
            let Some(op) = parse_ops(token).unwrap().pop() else {
                assert_eq!(*button, Button::Divide(0)); // the only button the parser drops
                continue;
            };
            let values = (0..3000).chain([1 << 40, 98_765_432_101, u64::MAX / 3, u64::MAX]);
            for value in values {
                let expected = press(u128::from(value), button).and_then(|r| u64::try_from(r).ok());
                assert_eq!(apply(value, &op), expected, "{token} on {value}");
            }
        }
    }

    #[test]
    fn test_replace_digits_matches_string_replace() {
        let digits = |s: &str| s.bytes().map(|b| b - b'0').collect::<Vec<_>>();
        let patterns = [
            "0", "1", "5", "9", "00", "10", "11", "12", "007", "45", "000",
        ];
        let values = (0..2000).chain([1_000_000, 101_101_101, u64::MAX / 7, u64::MAX]);
        for value in values {
            for from in patterns {
                for to in patterns {
                    let expected = value.to_string().replace(from, to).parse::<u64>().ok();
                    let result = replace_digits(value, &digits(from), &digits(to));
                    assert_eq!(result, expected, "{value} with {from}->{to}");
                }
            }
        }
    }

    #[test]
    fn test_octal_as_decimal_matches_format() {
        let values = (0..100_000).chain((0..64).map(|bit| 1u64 << bit)).chain([
            u64::MAX,
            8u64.pow(20) - 1, // 20 octal sevens: too big for u64 as a decimal number
            8u64.pow(19) - 1, // 19 octal sevens: fits
        ]);
        for value in values {
            let expected = format!("{value:o}").parse::<u64>().ok();
            assert_eq!(octal_as_decimal(value), expected, "{value}");
        }
    }

    #[test]
    fn test_edge_cases_from_statement() {
        let op = |token: &str| parse_ops(token).unwrap().pop().unwrap();
        assert_eq!(apply(0, &op("[0->8]")), Some(8)); // 0 has the digit 0
        assert_eq!(apply(10, &op("[1->0]")), Some(0)); // "00" is 0
        assert_eq!(apply(0, &op("[05]")), Some(5)); // 0 is replaced
        assert_eq!(apply(3, &op("[05]")), Some(305)); // leading zero kept when appending
        assert_eq!(apply(0, &op("[bksp]")), Some(0));
        assert_eq!(op("[/99999999999999999999999]"), Op::Multiply(0));
        assert_eq!(parse_ops("[/0] [oct]"), Some(vec![Op::Octal]));
        // 10^11 squared does not fit in u64: both versions give no answer.
        let input = "[100000000000] [*100000000000]";
        assert_eq!(part_one(input), None);
        assert_eq!(part_one_naive(input), None);
    }

    #[test]
    fn test_seen_bitmap_and_hash_set() {
        let mut seen = Seen::new();
        for value in [0, 5, Seen::SMALL - 1, Seen::SMALL, 1 << 40, u64::MAX] {
            assert!(seen.insert(value), "first insert of {value}");
            assert!(!seen.insert(value), "second insert of {value}");
        }
        assert!(seen.insert(6));
    }

    #[test]
    fn test_reachable_example_values() {
        let buttons = parse_buttons(&advent_of_code::template::read_file("examples", DAY)).unwrap();
        let mut values: Vec<u128> = reachable(&buttons, 3).into_iter().collect();
        values.sort_unstable();
        let expected = [
            0, 1, 2, 4, 5, 8, 9, 11, 13, 36, 40, 49, 81, 89, 99, 119, 121, 143, 729, 819, 891, 999,
        ];
        assert_eq!(values, expected);
    }

    #[test]
    fn test_press_examples_from_statement() {
        assert_eq!(press(0, &Button::Append("3".into())), Some(3));
        assert_eq!(press(3, &Button::Append("3".into())), Some(33));
        assert_eq!(press(0, &Button::Multiply(11)), Some(0));
        assert_eq!(press(123, &Button::Multiply(11)), Some(1353));
        assert_eq!(press(118, &Button::Divide(7)), Some(16));
        assert_eq!(press(16, &Button::Divide(7)), Some(2));
        assert_eq!(
            press(101, &Button::Replace("1".into(), "8".into())),
            Some(808)
        );
        assert_eq!(press(0, &Button::Replace("0".into(), "8".into())), Some(8));
        assert_eq!(press(123, &Button::Octal), Some(173));
        assert_eq!(press(173, &Button::Octal), Some(255));
        assert_eq!(press(26, &Button::Backspace), Some(2));
        assert_eq!(press(2, &Button::Backspace), Some(0));
        assert_eq!(press(0, &Button::Backspace), Some(0));
    }

    #[test]
    fn test_parse_rejects_unknown_buttons() {
        assert_eq!(parse_buttons("[9] [sqrt]"), None);
        assert_eq!(parse_buttons("[a->1]"), None);
        assert_eq!(parse_ops("[9] [sqrt]"), None);
        assert_eq!(parse_ops("[a->1]"), None);
        assert_eq!(parse_ops("[1->]"), None);
        assert_eq!(parse_ops("9"), None);
    }

    #[test]
    fn test_part_two() {
        let result = part_two(&advent_of_code::template::read_file("examples", DAY));
        assert_eq!(result, None);
    }
}
