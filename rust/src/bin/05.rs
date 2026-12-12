//! Day 5: Rhythmic Factory. Algorithm, optimisations and measurements: `docs/day05.md`.

use advent_of_code::fx::FxHashSet;
use std::collections::HashSet;
use std::num::IntErrorKind;

advent_of_code::solution!(5);

/// One microwave button.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Button {
    /// `[A]`: append the digits of A (replaces a displayed 0).
    Append(String),
    /// `[*A]`; an A above `u128::MAX` is stored as `u128::MAX` (same result on a `u64` display).
    Multiply(u128),
    /// `[/A]`: integer division, rounded down; A saturates like in `Multiply`.
    Divide(u128),
    /// `[A->B]`: replace every occurrence of A in the decimal digits with B.
    Replace(String, String),
    /// `[oct]`: the octal digits, read as a decimal number.
    Octal,
    /// `[bksp]`: drop the last digit.
    Backspace,
}

/// `true` for a non-empty string of ASCII digits (`str::parse` would also accept a leading `+`).
fn is_number(s: &str) -> bool {
    !s.is_empty() && s.bytes().all(|b| b.is_ascii_digit())
}

/// `s` as a number (like `str::parse`), `u128::MAX` if it is a valid number too large for `u128`.
/// `None` if it is not a number at all. Part of the naive version.
fn parse_saturating(s: &str) -> Option<u128> {
    match s.parse() {
        Ok(number) => Some(number),
        Err(e) if *e.kind() == IntErrorKind::PosOverflow => Some(u128::MAX),
        Err(_) => None,
    }
}

/// `None` only for an unknown or malformed button; numbers of any size are accepted.
pub fn parse_buttons(input: &str) -> Option<Vec<Button>> {
    input
        .split_whitespace()
        .map(|token| {
            let inner = token.strip_prefix('[')?.strip_suffix(']')?;
            Some(match inner {
                "oct" => Button::Octal,
                "bksp" => Button::Backspace,
                _ if inner.starts_with('*') => Button::Multiply(parse_saturating(&inner[1..])?),
                _ if inner.starts_with('/') => Button::Divide(parse_saturating(&inner[1..])?),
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

/// The display after pressing `button`, or `None` if the press does nothing: its exact result
/// exceeds `u64::MAX` (the same limit as the optimised version), or it divides by 0.
/// Results that do not even fit into `u128` fail to parse or overflow, which is `None` as well.
fn press(value: u128, button: &Button) -> Option<u128> {
    let result = match button {
        Button::Append(digits) if value == 0 => digits.parse().ok(),
        Button::Append(digits) => format!("{value}{digits}").parse().ok(),
        Button::Multiply(factor) => value.checked_mul(*factor),
        Button::Divide(divisor) => value.checked_div(*divisor),
        Button::Replace(from, to) => value.to_string().replace(from.as_str(), to).parse().ok(),
        Button::Octal => format!("{value:o}").parse().ok(),
        Button::Backspace => Some(value / 10),
    };
    result.filter(|&new| new <= u128::from(u64::MAX))
}

/// All values reachable with at most `presses` presses from 0 (breadth-first, level by level).
/// Part of the naive version.
fn reachable(buttons: &[Button], presses: usize) -> HashSet<u128> {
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
    /// Never 0: `[/0]` never does anything, so the parser drops it.
    Divide(u64),
    /// `[A->B]` with a single digit on each side (all of them in our input): [`replace_digit`].
    ReplaceDigit(u8, u8),
    /// `[A->B]` with longer patterns, on the decimal digits (one digit per byte, most
    /// significant first): [`replace_digits_general`].
    Replace {
        from: Vec<u8>,
        to: Vec<u8>,
    },
    Octal,
    Backspace,
}

/// `s` as a `u64` (like `str::parse`): `Some(None)` if it is a valid number too large for `u64`,
/// `None` if it is not a number at all.
fn parse_u64_or_too_big(s: &str) -> Option<Option<u64>> {
    match s.parse() {
        Ok(number) => Some(Some(number)),
        Err(e) if *e.kind() == IntErrorKind::PosOverflow => Some(None),
        Err(_) => None,
    }
}

/// Parses the buttons straight into [`Op`]s. `None` only for an unknown or malformed button:
/// a number too large for `u64` never makes parsing fail. A press whose exact result exceeds
/// `u64::MAX` does nothing (see [`apply`]), so such buttons become:
/// - `[*A]`, A > `u64::MAX`: 0 stays 0 and any other display overflows, so the button never
///   changes anything and is dropped (like `[/0]`, which never does anything either);
/// - `[/A]`, A > `u64::MAX`: always 0, the same as `[*0]`;
/// - `[A]` with 20+ digits (`10^len` does not fit): on display 0 it gives A without its leading
///   zeros if that fits, and on any other display it overflows. See [`append_long`].
pub fn parse_ops(input: &str) -> Option<Vec<Op>> {
    let digits = |s: &str| s.bytes().map(|b| b - b'0').collect();
    // Every button takes at least 4 bytes ("[9] "), so this never reallocates.
    let mut ops = Vec::with_capacity(input.len() / 4 + 1);
    for token in input.split_whitespace() {
        let inner = token.strip_prefix('[')?.strip_suffix(']')?;
        ops.push(match inner {
            "oct" => Op::Octal,
            "bksp" => Op::Backspace,
            _ if inner.starts_with('*') => match parse_u64_or_too_big(&inner[1..])? {
                Some(factor) => Op::Multiply(factor),
                None => continue,
            },
            _ if inner.starts_with('/') => match parse_u64_or_too_big(&inner[1..])? {
                Some(0) => continue,
                Some(divisor) => Op::Divide(divisor),
                // Any `u64` divided by more than `u64::MAX` is 0, the same as multiplying by 0.
                None => Op::Multiply(0),
            },
            _ if inner.contains("->") => {
                let (from, to) = inner.split_once("->")?;
                if !is_number(from) || !is_number(to) {
                    return None;
                }
                match (from.as_bytes(), to.as_bytes()) {
                    (&[from], &[to]) => Op::ReplaceDigit(from - b'0', to - b'0'),
                    _ => Op::Replace {
                        from: digits(from),
                        to: digits(to),
                    },
                }
            }
            _ if is_number(inner) => {
                let number = parse_u64_or_too_big(inner)?;
                match u32::try_from(inner.len()).map(|len| 10u64.checked_pow(len)) {
                    Ok(Some(scale)) => Op::Append {
                        number: number?, // fewer than 20 digits always fit
                        scale,
                    },
                    _ => match append_long(number) {
                        Some(op) => op,
                        None => continue,
                    },
                }
            }
            _ => return None,
        });
    }
    Some(ops)
}

/// `[A]` with 20+ digits, whose `10^len` does not fit into `u64`. Every non-zero display
/// overflows, so only display 0 can change, to `number` (A without leading zeros; `None` if it
/// does not fit). `None` means the button never does anything and is dropped: A does not fit,
/// or A is 0 (0 stays 0). Otherwise `scale = u64::MAX` reuses the normal [`Op::Append`]:
/// `value * u64::MAX` overflows for `value >= 2`, and `1 * u64::MAX + number` for `number >= 1`.
fn append_long(number: Option<u64>) -> Option<Op> {
    number
        .filter(|&number| number != 0)
        .map(|number| Op::Append {
            number,
            scale: u64::MAX,
        })
}

/// [`replace_digits_general`] for one digit `from` and one digit `to` ([`Op::ReplaceDigit`]):
/// no digit buffer and no pattern matching, just `% 10` and `/ 10` from the lowest digit up,
/// swapping `from` for `to`.
/// A leading `to = 0` simply adds nothing, so leading zeros disappear on their own.
fn replace_digit(value: u64, from: u8, to: u8) -> Option<u64> {
    let (from, to) = (u64::from(from), u64::from(to));
    let mut result = 0u64;
    let mut place = 1u64;
    let mut rest = value;
    loop {
        let digit = rest % 10;
        let digit = if digit == from { to } else { digit };
        result = result.checked_add(digit.checked_mul(place)?)?;
        rest /= 10;
        if rest == 0 {
            return Some(result);
        }
        // `value` has another digit, so `place * 10 <= value` fits in u64 as well.
        place *= 10;
    }
}

/// Replaces every non-overlapping occurrence of `from` in the decimal digits of `value` by `to`,
/// left to right like `str::replace`; leading zeros of the result disappear (10 with 1->0 is 0).
/// `None` if the result does not fit in `u64`. Patterns of any length; the parser gives
/// single-digit patterns the fast path [`replace_digit`] instead (this is its reference).
pub fn replace_digits_general(value: u64, from: &[u8], to: &[u8]) -> Option<u64> {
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
fn octal_as_decimal(mut value: u64) -> Option<u64> {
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

/// The display after pressing `op`. `None` means the exact result does not fit in `u64`, so the
/// press does nothing (in both parts).
pub fn apply(value: u64, op: &Op) -> Option<u64> {
    match *op {
        Op::Append { number, .. } if value == 0 => Some(number),
        Op::Append { number, scale } => value.checked_mul(scale)?.checked_add(number),
        Op::Multiply(factor) => value.checked_mul(factor),
        Op::Divide(divisor) => Some(value / divisor),
        Op::ReplaceDigit(from, to) => replace_digit(value, from, to),
        Op::Replace { ref from, ref to } => replace_digits_general(value, from, to),
        Op::Octal => octal_as_decimal(value),
        Op::Backspace => Some(value / 10),
    }
}

/// Sets bit `value` of the bitmap `bits`; `true` if it was not set yet (like `HashSet::insert`).
fn test_and_set(bits: &mut [u64], value: u64) -> bool {
    let (word, bit) = ((value / 64) as usize, 1 << (value % 64));
    let new = bits[word] & bit == 0;
    bits[word] |= bit;
    new
}

/// Set of seen values: a bitmap for values below [`Seen::SMALL`], an Fx hash set above.
/// Small values (all of them in our input, max 999) cost one bit test, no hashing at all.
pub struct Seen {
    small: Vec<u64>,
    large: FxHashSet<u64>,
}

impl Seen {
    const SMALL: u64 = 1 << 12;

    pub fn new() -> Self {
        Self {
            small: vec![0; (Self::SMALL / 64) as usize],
            large: FxHashSet::default(),
        }
    }

    /// Adds `value`; `true` if it was not there yet (like `HashSet::insert`).
    pub fn insert(&mut self, value: u64) -> bool {
        if value < Self::SMALL {
            test_and_set(&mut self.small, value)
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
/// summed as soon as it is first seen, and the two level buffers are reused. A press whose
/// result does not fit in `u64` does nothing; `None` only if the sum itself does not fit.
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
                if let Some(new) = apply(value, op)
                    && insert(new)
                {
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

// ---------------------------------------------------------------------------------------------
// Part two: any number of presses, but the display shows at most four digits. A press whose
// result would not fit does nothing, so the search space is just 0..=9999.
// ---------------------------------------------------------------------------------------------

/// Largest value the four-digit display can show.
pub const DISPLAY_MAX: u64 = 9999;

/// All values reachable from 0 with any number of presses, where a press whose result exceeds
/// `max` (or does nothing anyway, see [`press`]) leaves the display unchanged. Part of the naive
/// version: string-based `press` on `u128`, std `HashSet`, breadth-first until nothing is new.
fn reachable_bounded(buttons: &[Button], max: u128) -> HashSet<u128> {
    let mut seen = HashSet::from([0]);
    let mut frontier = vec![0];
    while !frontier.is_empty() {
        let mut next = Vec::new();
        for &value in &frontier {
            for button in buttons {
                if let Some(new) = press(value, button).filter(|&new| new <= max)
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

pub fn part_two_naive(input: &str) -> Option<u64> {
    let buttons = parse_buttons(input)?;
    let sum: u128 = reachable_bounded(&buttons, u128::from(DISPLAY_MAX))
        .iter()
        .sum();
    u64::try_from(sum).ok()
}

/// Depth-first search over all values `<= max` with any "seen" set given as
/// `insert(value) -> newly inserted` (so the benchmark can compare sets). The order of visits
/// does not matter, only which values are reachable, so a stack replaces the BFS levels.
/// `None` from `apply` (the result does not fit in `u64`) certainly exceeds `max`: no-op.
pub fn sum_reachable_bounded_with(
    ops: &[Op],
    max: u64,
    mut insert: impl FnMut(u64) -> bool,
) -> u64 {
    insert(0);
    let mut sum = 0;
    // Every value is pushed at most once, so this never reallocates (for small bounds).
    let mut stack = Vec::with_capacity(usize::try_from(max).map_or(0, |m| m.min(1 << 16) + 1));
    stack.push(0);
    while let Some(value) = stack.pop() {
        for op in ops {
            if let Some(new) = apply(value, op).filter(|&new| new <= max)
                && insert(new)
            {
                sum += new;
                stack.push(new);
            }
        }
    }
    sum
}

/// Sum of all values reachable within a display of at most `max` (small, e.g. 9999): the
/// "seen" set is a bitmap with exactly one bit per possible value (157 × u64 for 9999).
pub fn sum_reachable_bounded(ops: &[Op], max: u64) -> u64 {
    let mut seen = vec![0u64; (max / 64 + 1) as usize];
    sum_reachable_bounded_with(ops, max, |value| test_and_set(&mut seen, value))
}

pub fn part_two(input: &str) -> Option<u64> {
    Some(sum_reachable_bounded(&parse_ops(input)?, DISPLAY_MAX))
}

#[cfg(test)]
mod tests {
    use super::*;
    use advent_of_code::rng::XorShift;

    /// Buttons for the cross-checks: every kind, multi-digit patterns, leading zeros, `[/0]`,
    /// and numbers too large for `u64` (and even `u128`).
    const POOL: [&str; 30] = [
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
        "[00000000000000000001]",
        "[*99999999999999999999]",
        "[123456789012345678901]",
        "[1->11111111111111111111111111111111111111111]",
        "[*340282366920938463463374607431768211456]", // u128::MAX + 1
        "[0000000000000000000000000000000000000000007]",
    ];

    /// `count` random buttons from [`POOL`], separated by spaces.
    fn random_buttons(rng: &mut XorShift, count: usize) -> String {
        (0..count)
            .map(|_| POOL[rng.below(POOL.len())])
            .collect::<Vec<_>>()
            .join(" ")
    }

    #[test]
    fn test_part_one() {
        let input = advent_of_code::template::read_file("examples", DAY);
        assert_eq!(part_one(&input), Some(4268));
        assert_eq!(part_one_naive(&input), Some(4268));
    }

    #[test]
    fn test_optimised_matches_naive_on_random_buttons() {
        let mut rng = XorShift(0x2026_1205);
        for _ in 0..500 {
            let count = 1 + rng.below(8);
            let input = random_buttons(&mut rng, count);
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
            let op = parse_ops(token).unwrap().pop();
            let values = (0..3000).chain([1 << 40, 98_765_432_101, u64::MAX / 3, u64::MAX]);
            for value in values {
                let expected = press(u128::from(value), button).map(|r| u64::try_from(r).unwrap());
                match &op {
                    Some(op) => assert_eq!(apply(value, op), expected, "{token} on {value}"),
                    // A dropped button must never change anything.
                    None => assert!(expected.is_none_or(|r| r == value), "{token} on {value}"),
                }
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
                    let (from_digits, to_digits) = (digits(from), digits(to));
                    let general = replace_digits_general(value, &from_digits, &to_digits);
                    assert_eq!(general, expected, "general: {value} with {from}->{to}");
                    if let (&[from], &[to]) = (&from_digits[..], &to_digits[..]) {
                        let fast = replace_digit(value, from, to);
                        assert_eq!(fast, expected, "{value} with {from}->{to}");
                    }
                }
            }
        }
    }

    #[test]
    fn test_replace_digit_fast_path_matches_general() {
        // Every single-digit pair on 0..=99_999 and on the largest u64 values (overflow).
        let values = (0..100_000).chain((0..1000).map(|k| u64::MAX - k));
        for value in values {
            for from in 0..10 {
                for to in 0..10 {
                    let expected = replace_digits_general(value, &[from], &[to]);
                    assert_eq!(
                        replace_digit(value, from, to),
                        expected,
                        "{value} {from}->{to}"
                    );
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
        // 10^11 squared does not fit in u64: that press does nothing, in both versions.
        let input = "[100000000000] [*100000000000]";
        assert_eq!(part_one(input), Some(100_000_000_000));
        assert_eq!(part_one_naive(input), Some(100_000_000_000));
        // Only a sum that does not fit in u64 gives no answer.
        let input = "[9999999999999999999] [/2] [bksp]"; // about 1.9 · 10^19
        assert_eq!(part_one(input), None);
        assert_eq!(part_one_naive(input), None);
    }

    #[test]
    fn test_numbers_too_large_for_u64() {
        let ops = |input: &str| parse_ops(input).unwrap();
        // [A] with 20+ digits: display 0 shows A without leading zeros, if that fits.
        for (token, on_zero) in [
            ("[00000000000000000001]", Some(1)),
            ("[0000000000000000000000000000000000000000007]", Some(7)),
            ("[00018446744073709551615]", Some(u64::MAX)),
            ("[18446744073709551616]", None), // u64::MAX + 1
            ("[123456789012345678901]", None),
            ("[00000000000000000000]", Some(0)),
        ] {
            let button = &parse_buttons(token).unwrap()[0];
            assert_eq!(press(0, button).map(|r| r as u64), on_zero, "{token} on 0");
            let op = ops(token).pop();
            let apply_on = |value| op.as_ref().map_or(Some(value), |op| apply(value, op));
            assert_eq!(apply_on(0), on_zero.or(Some(0)), "{token} on 0"); // None: no-op
            for value in [1, 2, 10, u64::MAX] {
                assert_eq!(press(u128::from(value), button), None, "{token} on {value}");
                assert!(
                    apply_on(value).is_none_or(|r| r == value),
                    "{token} on {value}"
                );
            }
        }
        // [*A] with A > u64::MAX: 0 on display 0, does not fit otherwise (so it is dropped).
        for token in [
            "[*99999999999999999999]",
            "[*340282366920938463463374607431768211456]",
        ] {
            let button = &parse_buttons(token).unwrap()[0];
            assert_eq!(press(0, button), Some(0));
            assert_eq!(press(1, button), None);
            assert_eq!(ops(token), []);
        }
        // [/A] with A > u64::MAX: always 0.
        for token in [
            "[/18446744073709551616]",
            "[/340282366920938463463374607431768211456]",
        ] {
            let button = &parse_buttons(token).unwrap()[0];
            assert_eq!(press(u128::from(u64::MAX), button), Some(0));
            assert_eq!(ops(token), [Op::Multiply(0)]);
        }
        // Examples from the code review.
        let input = "[00000000000000000001] [*99999999999999999999]";
        assert_eq!(part_two(input), Some(1));
        assert_eq!(part_two_naive(input), Some(1));
        assert_eq!(part_one(input), Some(1));
        assert_eq!(part_one_naive(input), Some(1));
        let input = "[1] [1->11111111111111111111111111111111111111111]";
        assert_eq!(part_one(input), Some(1 + 11 + 111));
        assert_eq!(part_one_naive(input), part_one(input));
        // Still rejected: not a number at all.
        for bad in ["[*]", "[*x]", "[/]", "[/1x]"] {
            assert_eq!(parse_ops(bad), None, "{bad}");
            assert_eq!(parse_buttons(bad), None, "{bad}");
        }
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
        // Part two uses the same example buttons as part one.
        let input = advent_of_code::template::read_file("examples", DAY);
        assert_eq!(part_two(&input), Some(35_332_647));
        assert_eq!(part_two_naive(&input), Some(35_332_647));
    }

    #[test]
    fn test_part_two_display_limit_from_statement() {
        let op = parse_ops("[*2]").unwrap().pop().unwrap();
        let bounded = |value| apply(value, &op).filter(|&new| new <= DISPLAY_MAX);
        assert_eq!(bounded(4096), Some(8192));
        assert_eq!(bounded(8192), None); // 16384 has five digits: the press does nothing
        // [1] [*2]: 1, 11, 111, 1111 and all doublings that stay within four digits.
        let mut expected = HashSet::new();
        let mut todo = vec![0u64];
        while let Some(v) = todo.pop() {
            if v <= DISPLAY_MAX && expected.insert(v) {
                todo.extend([if v == 0 { 1 } else { v * 10 + 1 }, v * 2]);
            }
        }
        assert_eq!(part_two("[1] [*2]"), Some(expected.iter().sum()));
        assert_eq!(part_two_naive("[1] [*2]"), Some(expected.iter().sum()));
    }

    #[test]
    fn test_part_two_edge_cases() {
        // Nothing but 0: no-op buttons, [/0] (naive: division by zero is a no-op too).
        for input in ["[bksp]", "[*5] [/3]", "[/0] [0->0]"] {
            assert_eq!(part_two(input), Some(0), "{input}");
            assert_eq!(part_two_naive(input), Some(0), "{input}");
        }
        // Every value 0..=9999: append each digit.
        let digits = "[0] [1] [2] [3] [4] [5] [6] [7] [8] [9]";
        assert_eq!(part_two(digits), Some((0..=DISPLAY_MAX).sum()));
        assert_eq!(part_two_naive(digits), Some((0..=DISPLAY_MAX).sum()));
        // Too big from the first press: [12345] never fits, [*A] with a 15-digit A never helps.
        let input = "[12345] [7] [*100000000000000] [oct]";
        assert_eq!(part_two(input), part_two_naive(input));
        assert_eq!(part_two(input), Some(75_019)); // value from an independent Python script
        // u64 overflow inside `apply` (10^19 · 10^19) is just one more "does nothing".
        let input = "[1] [*10000000000000000000]";
        assert_eq!(part_two(input), Some(1 + 11 + 111 + 1111));
        assert_eq!(part_two_naive(input), part_two(input));
        // An [A] with 20+ digits that does not fit u64 never does anything (in both versions).
        let input = "[1] [123456789012345678901]";
        assert_eq!(part_two(input), Some(1 + 11 + 111 + 1111));
        assert_eq!(part_two_naive(input), Some(1 + 11 + 111 + 1111));
    }

    #[test]
    fn test_part_two_optimised_matches_naive_on_random_buttons() {
        let mut rng = XorShift(0x2026_0502);
        for _ in 0..200 {
            let count = 1 + rng.below(6);
            let input = random_buttons(&mut rng, count);
            assert_eq!(part_two(&input), part_two_naive(&input), "buttons: {input}");
        }
        let all = POOL.join(" ");
        assert_eq!(part_two(&all), part_two_naive(&all));
    }

    #[test]
    fn test_part_two_bounded_search_with_other_bounds() {
        // Small and odd bounds (bitmap edges at 63/64) against the naive search.
        let all = POOL.join(" ");
        let buttons = parse_buttons(&all).unwrap();
        let ops = parse_ops(&all).unwrap();
        for max in [0, 1, 9, 63, 64, 99, 999, 4095, 4096, 12_345] {
            let naive: u128 = reachable_bounded(&buttons, u128::from(max)).iter().sum();
            assert_eq!(
                u128::from(sum_reachable_bounded(&ops, max)),
                naive,
                "max {max}"
            );
        }
    }
}
