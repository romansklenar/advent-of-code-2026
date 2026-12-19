//! Day 5: Rhythmic Factory. Algorithm and measurements: `docs/day05.md`.
//!
//! Both parts use the shared reference algorithm (`../docs/algorithms.md`): three BFS levels with
//! the default `HashSet` (part one) and a BFS over the four-digit screen with a `Vec<bool>` of
//! 10 000 (part two), sharing one arithmetic `press`. The contract follows the Rattle port: a
//! multi-digit `[A->B]` replaces left to right without overlaps, `[/0]` and unknown tokens are
//! malformed, and a number or value beyond `u64` is unsupported (`None`).

use std::collections::{HashSet, VecDeque};

advent_of_code::solution!(5);

/// One microwave button.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Button {
    /// `[A]`: append the digits of `A`, as `value * shift + a` with `shift` = 10 to the number of
    /// digits, so leading zeros in `A` count and a displayed 0 is simply replaced.
    Append { a: u64, shift: u64 },
    /// `[*A]`
    Multiply(u64),
    /// `[/A]`, rounded down; `A > 0`.
    Divide(u64),
    /// `[A->B]`: replace every occurrence of the digits `A` with `B`, left to right.
    Replace(Vec<u8>, Vec<u8>),
    /// `[oct]`: the octal digits, read back as a decimal number.
    Octal,
    /// `[bksp]`: drop the last digit.
    Backspace,
}

/// Is `text` a non-empty run of ASCII digits?
fn is_digits(text: &[u8]) -> bool {
    !text.is_empty() && text.iter().all(u8::is_ascii_digit)
}

/// The number written by ASCII `digits` (leading zeros allowed); `None` on `u64` overflow.
fn value_of(digits: &[u8]) -> Option<u64> {
    digits.iter().try_fold(0u64, |value, &b| {
        value.checked_mul(10)?.checked_add(u64::from(b - b'0'))
    })
}

/// The ASCII digits of `value` in `base` (2..=10), `"0"` for 0, at the end of a buffer large
/// enough for any `u64` in base 8: `&buf[start..]`.
fn digits_of(mut value: u64, base: u64, buf: &mut [u8; 22]) -> &[u8] {
    let mut start = buf.len();
    loop {
        start -= 1;
        buf[start] = b'0' + (value % base) as u8;
        value /= base;
        if value == 0 {
            break;
        }
    }
    &buf[start..]
}

/// One token such as `[12]`, `[*3]`, `[/2]`, `[1->9]`, `[oct]` or `[bksp]`; `None` for anything
/// else, for `[/0]` and for a number beyond `u64`.
fn parse_button(token: &str) -> Option<Button> {
    let inner = token.strip_prefix('[')?.strip_suffix(']')?;
    let text = inner.as_bytes();
    let button = match inner {
        "oct" => Button::Octal,
        "bksp" => Button::Backspace,
        _ if inner.contains("->") => {
            let (from, to) = inner.split_once("->")?;
            if !is_digits(from.as_bytes()) || !is_digits(to.as_bytes()) {
                return None;
            }
            Button::Replace(from.as_bytes().to_vec(), to.as_bytes().to_vec())
        }
        _ if inner.starts_with('*') || inner.starts_with('/') => {
            let operand = &text[1..];
            if !is_digits(operand) {
                return None;
            }
            let a = value_of(operand)?;
            match text[0] {
                b'*' => Button::Multiply(a),
                _ if a == 0 => return None, // division by zero
                _ => Button::Divide(a),
            }
        }
        _ if is_digits(text) => {
            let shift = text
                .iter()
                .try_fold(1u64, |shift, _| shift.checked_mul(10))?;
            Button::Append {
                a: value_of(text)?,
                shift,
            }
        }
        _ => return None,
    };
    Some(button)
}

/// The buttons, separated by any whitespace.
pub fn parse(input: &str) -> Option<Vec<Button>> {
    input.split_whitespace().map(parse_button).collect()
}

/// The value after pressing `button` on `value`, with no display limit; `None` if it overflows
/// a `u64`.
fn press(button: &Button, value: u64) -> Option<u64> {
    match button {
        Button::Append { a, shift } => value.checked_mul(*shift)?.checked_add(*a),
        Button::Multiply(a) => value.checked_mul(*a),
        Button::Divide(a) => Some(value / a),
        Button::Replace(from, to) => {
            let mut buf = [0; 22];
            let digits = digits_of(value, 10, &mut buf);
            let mut out = 0u64;
            let mut i = 0;
            while i < digits.len() {
                let written: &[u8] = if digits[i..].starts_with(from) {
                    i += from.len();
                    to
                } else {
                    i += 1;
                    &digits[i - 1..i]
                };
                for &d in written {
                    out = out.checked_mul(10)?.checked_add(u64::from(d - b'0'))?;
                }
            }
            Some(out)
        }
        Button::Octal => value_of(digits_of(value, 8, &mut [0; 22])),
        Button::Backspace => Some(value / 10),
    }
}

/// The sum of the distinct values reachable from 0 in at most three presses, level by level.
/// A value or sum beyond `u64` is unsupported (`None`).
pub fn part_one(input: &str) -> Option<u64> {
    let buttons = parse(input)?;
    let mut seen = HashSet::from([0u64]);
    let mut frontier = vec![0u64];
    for _ in 0..3 {
        let mut next = Vec::new();
        for &value in &frontier {
            for button in &buttons {
                let after = press(button, value)?;
                if seen.insert(after) {
                    next.push(after);
                }
            }
        }
        frontier = next;
    }
    seen.iter()
        .try_fold(0u64, |sum, &value| sum.checked_add(value))
}

/// The largest value a four-digit screen can show.
pub const SCREEN_MAX: u64 = 9999;

/// The sum of every value the four-digit screen can reach from 0 with any number of presses; a
/// press whose result does not fit the screen (or a `u64`) does nothing. The puzzle bounds the
/// domain, so the visited set is a `Vec<bool>` of 10 000.
pub fn part_two(input: &str) -> Option<u64> {
    let buttons = parse(input)?;
    let mut seen = vec![false; SCREEN_MAX as usize + 1];
    seen[0] = true;
    let mut queue = VecDeque::from([0u64]);
    let mut total = 0; // at most 10^4 values below 10^4: cannot overflow
    while let Some(value) = queue.pop_front() {
        total += value;
        for button in &buttons {
            if let Some(after) = press(button, value)
                && after <= SCREEN_MAX
                && !seen[after as usize]
            {
                seen[after as usize] = true;
                queue.push_back(after);
            }
        }
    }
    Some(total)
}

// --- Naive twins (test oracles): the buttons on decimal strings ---------------------------------

/// [`press`] the straightforward way, on the decimal string: `format!`, `str::replace`
/// (left to right, without overlaps) and `parse`, which fails exactly when the result does not
/// fit a `u64`.
fn press_naive(button: &str, value: u64) -> Option<u64> {
    let inner = &button[1..button.len() - 1];
    let shown = if let Some((from, to)) = inner.split_once("->") {
        value.to_string().replace(from, to)
    } else if let Some(factor) = inner.strip_prefix('*') {
        return value.checked_mul(factor.parse().ok()?);
    } else if let Some(divisor) = inner.strip_prefix('/') {
        return Some(value / divisor.parse::<u64>().ok()?);
    } else if inner == "oct" {
        format!("{value:o}")
    } else if inner == "bksp" {
        return Some(value / 10);
    } else if value == 0 {
        inner.to_string()
    } else {
        format!("{value}{inner}")
    };
    shown.parse().ok()
}

/// The buttons as tokens for [`press_naive`], validated by [`parse`] (the same contract).
fn tokens(input: &str) -> Option<Vec<&str>> {
    parse(input)?;
    Some(input.split_whitespace().collect())
}

/// Part one the straightforward way: string presses, levels of a `HashSet`, sum at the end.
pub fn part_one_naive(input: &str) -> Option<u64> {
    let buttons = tokens(input)?;
    let mut seen = HashSet::from([0u64]);
    for _ in 0..3 {
        let mut next = seen.clone();
        for &value in &seen {
            for button in &buttons {
                next.insert(press_naive(button, value)?);
            }
        }
        seen = next;
    }
    seen.iter()
        .try_fold(0u64, |sum, &value| sum.checked_add(value))
}

/// Part two the straightforward way: string presses into a `HashSet`, repeated until nothing new.
pub fn part_two_naive(input: &str) -> Option<u64> {
    let buttons = tokens(input)?;
    let mut seen = HashSet::from([0u64]);
    loop {
        let mut next = seen.clone();
        for &value in &seen {
            for button in &buttons {
                if let Some(after) = press_naive(button, value).filter(|&v| v <= SCREEN_MAX) {
                    next.insert(after);
                }
            }
        }
        if next.len() == seen.len() {
            return Some(seen.iter().sum());
        }
        seen = next;
    }
}

/// The "best per language" variant: the earlier optimised version, restored from commit `90e72ff`
/// (`docs/day05.md`). Buttons are preparsed into arithmetic ops (a fast path for single-digit
/// `[A->B]`), part one keeps seen values below 4096 in a bitmap and larger ones in an
/// `FxHashSet`, part two searches depth-first with one bit per display value. Its contract
/// differs from the reference: numbers beyond `u64` saturate, `[/0]` is dropped, and in part one
/// a press beyond `u64` does nothing instead of giving `None`.
pub mod best {
    use advent_of_code::fx::FxHashSet;
    use std::num::IntErrorKind;

    /// `true` for a non-empty string of ASCII digits (`str::parse` would also accept a leading `+`).
    fn is_number(s: &str) -> bool {
        !s.is_empty() && s.bytes().all(|b| b.is_ascii_digit())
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
        /// `[A->B]` with a single digit on each side: [`replace_digit`].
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
    /// Small values cost one bit test, no hashing at all.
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

    /// Breadth-first search like the reference, with any "seen" set given as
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

    pub fn part_one_best(input: &str) -> Option<u64> {
        sum_reachable(&parse_ops(input)?, 3)
    }

    // ---------------------------------------------------------------------------------------------
    // Part two: any number of presses, but the display shows at most four digits. A press whose
    // result would not fit does nothing, so the search space is just 0..=9999.
    // ---------------------------------------------------------------------------------------------

    /// Largest value the four-digit display can show.
    pub const DISPLAY_MAX: u64 = 9999;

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

    pub fn part_two_best(input: &str) -> Option<u64> {
        Some(sum_reachable_bounded(&parse_ops(input)?, DISPLAY_MAX))
    }

    #[cfg(test)]
    mod tests {
        use super::*;
        use advent_of_code::rng::XorShift;
        use std::collections::HashSet;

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
        fn test_seen_bitmap_and_hash_set() {
            let mut seen = Seen::new();
            for value in [0, 5, Seen::SMALL - 1, Seen::SMALL, 1 << 40, u64::MAX] {
                assert!(seen.insert(value), "first insert of {value}");
                assert!(!seen.insert(value), "second insert of {value}");
            }
            assert!(seen.insert(6));
        }

        /// The pool buttons the reference accepts too (no `[/0]`, no number beyond `u64`).
        fn shared_pool() -> Vec<&'static str> {
            POOL.into_iter()
                .filter(|token| super::super::parse(token).is_some())
                .collect()
        }

        #[test]
        fn test_examples() {
            let input = advent_of_code::template::read_file("examples", super::super::DAY);
            assert_eq!(part_one_best(&input), Some(4268));
            assert_eq!(part_two_best(&input), Some(35_332_647));
        }

        #[test]
        fn test_apply_matches_naive_press() {
            for token in shared_pool() {
                let op = parse_ops(token).unwrap().pop().unwrap();
                let values = (0..3000).chain([1 << 40, 98_765_432_101, u64::MAX / 3, u64::MAX]);
                for value in values {
                    let expected = super::super::press_naive(token, value);
                    assert_eq!(apply(value, &op), expected, "{token} on {value}");
                }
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
            // 10^11 squared does not fit in u64: here that press does nothing (the reference gives
            // `None`).
            let input = "[100000000000] [*100000000000]";
            assert_eq!(part_one_best(input), Some(100_000_000_000));
            // Only a sum that does not fit in u64 gives no answer.
            let input = "[9999999999999999999] [/2] [bksp]"; // about 1.9 · 10^19
            assert_eq!(part_one_best(input), None);
            assert_eq!(super::super::part_one(input), None);
        }

        #[test]
        fn test_numbers_too_large_for_u64() {
            let ops = |input: &str| parse_ops(input).unwrap();
            // [A] with 20+ digits: display 0 shows A without leading zeros, if that fits; any other
            // display overflows, so the press does nothing.
            for (token, on_zero) in [
                ("[00000000000000000001]", Some(1)),
                ("[0000000000000000000000000000000000000000007]", Some(7)),
                ("[00018446744073709551615]", Some(u64::MAX)),
                ("[18446744073709551616]", None), // u64::MAX + 1
                ("[123456789012345678901]", None),
                ("[00000000000000000000]", Some(0)),
            ] {
                let op = ops(token).pop();
                let apply_on = |value| op.as_ref().map_or(Some(value), |op| apply(value, op));
                assert_eq!(apply_on(0), on_zero.or(Some(0)), "{token} on 0"); // None: no-op
                for value in [1, 2, 10, u64::MAX] {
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
                assert_eq!(ops(token), []);
            }
            // [/A] with A > u64::MAX: always 0.
            for token in [
                "[/18446744073709551616]",
                "[/340282366920938463463374607431768211456]",
            ] {
                assert_eq!(ops(token), [Op::Multiply(0)]);
            }
            // Examples from the code review.
            let input = "[00000000000000000001] [*99999999999999999999]";
            assert_eq!(part_two_best(input), Some(1));
            assert_eq!(part_one_best(input), Some(1));
            let input = "[1] [1->11111111111111111111111111111111111111111]";
            assert_eq!(part_one_best(input), Some(1 + 11 + 111));
            // Still rejected: not a number at all.
            for bad in ["[*]", "[*x]", "[/]", "[/1x]"] {
                assert_eq!(parse_ops(bad), None, "{bad}");
            }
        }

        #[test]
        fn test_reachable_example_values() {
            let ops = parse_ops(&advent_of_code::template::read_file(
                "examples",
                super::super::DAY,
            ))
            .unwrap();
            let mut seen = HashSet::new();
            sum_reachable_with(&ops, 3, |value| seen.insert(value));
            let mut values: Vec<u64> = seen.into_iter().collect();
            values.sort_unstable();
            let expected = [
                0, 1, 2, 4, 5, 8, 9, 11, 13, 36, 40, 49, 81, 89, 99, 119, 121, 143, 729, 819, 891,
                999,
            ];
            assert_eq!(values, expected);
        }

        #[test]
        fn test_parse_rejects_unknown_buttons() {
            assert_eq!(parse_ops("[9] [sqrt]"), None);
            assert_eq!(parse_ops("[a->1]"), None);
            assert_eq!(parse_ops("[1->]"), None);
            assert_eq!(parse_ops("9"), None);
        }

        #[test]
        fn test_part_two_display_limit_from_statement() {
            let op = parse_ops("[*2]").unwrap().pop().unwrap();
            let bounded = |value| apply(value, &op).filter(|&new| new <= DISPLAY_MAX);
            assert_eq!(bounded(4096), Some(8192));
            assert_eq!(bounded(8192), None); // 16384 has five digits: the press does nothing
            assert_eq!(
                part_two_best("[1] [*2]"),
                super::super::part_two("[1] [*2]")
            );
        }

        #[test]
        fn test_part_two_edge_cases() {
            // Nothing but 0: no-op buttons, [/0] (dropped here, malformed in the reference).
            for input in ["[bksp]", "[*5] [/3]", "[/0] [0->0]"] {
                assert_eq!(part_two_best(input), Some(0), "{input}");
            }
            // Every value 0..=9999: append each digit.
            let digits = "[0] [1] [2] [3] [4] [5] [6] [7] [8] [9]";
            assert_eq!(part_two_best(digits), Some((0..=DISPLAY_MAX).sum()));
            // Too big from the first press: [12345] never fits, [*A] with a 15-digit A never helps.
            let input = "[12345] [7] [*100000000000000] [oct]";
            assert_eq!(part_two_best(input), Some(75_019)); // value from an independent Python script
            // u64 overflow inside `apply` (10^19 · 10^19) is just one more "does nothing".
            let input = "[1] [*10000000000000000000]";
            assert_eq!(part_two_best(input), Some(1 + 11 + 111 + 1111));
            // An [A] with 20+ digits that does not fit u64 never does anything.
            let input = "[1] [123456789012345678901]";
            assert_eq!(part_two_best(input), Some(1 + 11 + 111 + 1111));
        }

        /// Random button sets the reference accepts: part two must agree with the naive twin; part
        /// one too, unless the naive twin rejects a press beyond `u64` (which does nothing here).
        #[test]
        fn test_best_matches_naive_on_random_buttons() {
            let pool = shared_pool();
            let mut rng = XorShift(0x2026_1205);
            for _ in 0..300 {
                let count = 1 + rng.below(7);
                let input = (0..count)
                    .map(|_| pool[rng.below(pool.len())])
                    .collect::<Vec<_>>()
                    .join(" ");
                let naive = super::super::part_one_naive(&input);
                assert!(naive.is_none() || part_one_best(&input) == naive, "{input}");
                assert_eq!(
                    part_two_best(&input),
                    super::super::part_two_naive(&input),
                    "{input}"
                );
            }
            let all = pool.join(" ");
            assert_eq!(part_two_best(&all), super::super::part_two_naive(&all));
            // More presses reach larger values (beyond the bitmap, so the Fx set is used too).
            let ops = parse_ops(&all).unwrap();
            let mut seen = HashSet::new();
            let expected = sum_reachable_with(&ops, 4, |value| seen.insert(value));
            assert_eq!(sum_reachable(&ops, 4), expected);
        }

        #[test]
        fn test_part_two_bounded_search_with_other_bounds() {
            // Small and odd bounds (bitmap edges at 63/64) against a plain search with the
            // reference's `press` on the shared pool.
            let all = shared_pool().join(" ");
            let buttons = super::super::parse(&all).unwrap();
            let ops = parse_ops(&all).unwrap();
            for max in [0, 1, 9, 63, 64, 99, 999, 4095, 4096, 12_345] {
                let mut seen = HashSet::from([0u64]);
                let mut todo = vec![0u64];
                while let Some(value) = todo.pop() {
                    for button in &buttons {
                        if let Some(after) = super::super::press(button, value)
                            && after <= max
                            && seen.insert(after)
                        {
                            todo.push(after);
                        }
                    }
                }
                let expected: u64 = seen.iter().sum();
                assert_eq!(sum_reachable_bounded(&ops, max), expected, "max {max}");
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use advent_of_code::rng::XorShift;

    /// Buttons for the cross-checks: every kind, multi-digit patterns and leading zeros.
    const POOL: [&str; 22] = [
        "[0]", "[1]", "[9]", "[05]", "[12]", "[*0]", "[*2]", "[*9]", "[*11]", "[/1]", "[/2]",
        "[/7]", "[0->8]", "[1->9]", "[1->0]", "[12->3]", "[9->45]", "[11->0]", "[00->1]", "[oct]",
        "[bksp]", "[007]",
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
    fn test_part_two() {
        let input = advent_of_code::template::read_file("examples", DAY);
        assert_eq!(part_two(&input), Some(35_332_647));
        assert_eq!(part_two_naive(&input), Some(35_332_647));
    }

    #[test]
    fn test_press_examples_from_statement() {
        let p = |token: &str, value| press(&parse_button(token).unwrap(), value);
        assert_eq!(p("[3]", 0), Some(3));
        assert_eq!(p("[3]", 3), Some(33));
        assert_eq!(p("[*11]", 0), Some(0));
        assert_eq!(p("[*11]", 123), Some(1353));
        assert_eq!(p("[/7]", 118), Some(16));
        assert_eq!(p("[1->8]", 101), Some(808));
        assert_eq!(p("[0->8]", 0), Some(8)); // 0 has the digit 0
        assert_eq!(p("[1->0]", 10), Some(0)); // "00" is 0
        assert_eq!(p("[oct]", 123), Some(173));
        assert_eq!(p("[bksp]", 26), Some(2));
        assert_eq!(p("[bksp]", 0), Some(0));
        assert_eq!(p("[05]", 0), Some(5)); // 0 is replaced
        assert_eq!(p("[05]", 3), Some(305)); // leading zero kept when appending
        // Multi-digit patterns: left to right, without overlaps.
        assert_eq!(p("[11->2]", 1111), Some(22));
        assert_eq!(p("[11->2]", 111), Some(21));
        assert_eq!(p("[12->3]", 1212), Some(33));
    }

    #[test]
    fn test_press_matches_naive() {
        for token in POOL {
            let button = parse_button(token).unwrap();
            let values = (0..3000).chain([1 << 40, 98_765_432_101, u64::MAX / 3, u64::MAX]);
            for value in values {
                assert_eq!(
                    press(&button, value),
                    press_naive(token, value),
                    "{token} on {value}"
                );
            }
        }
    }

    #[test]
    fn test_reference_matches_naive_on_random_buttons() {
        let mut rng = XorShift(0x2026_1205);
        for _ in 0..300 {
            let count = 1 + rng.below(7);
            let input = random_buttons(&mut rng, count);
            assert_eq!(part_one(&input), part_one_naive(&input), "buttons: {input}");
            assert_eq!(part_two(&input), part_two_naive(&input), "buttons: {input}");
        }
        let all = POOL.join(" ");
        assert_eq!(part_two(&all), part_two_naive(&all));
    }

    #[test]
    fn test_malformed_and_unsupported() {
        for bad in [
            "[9] [sqrt]",
            "[a->1]",
            "[1->]",
            "[->1]",
            "9",
            "[]",
            "[*]",
            "[/1x]",
            "[/0]",                      // division by zero is malformed
            "[+5]",                      // `str::parse` would accept the `+`
            "[*18446744073709551616]",   // a number beyond u64 is unsupported
            "[00000000000000000000001]", // 23 digits: the shift 10^23 is beyond u64
        ] {
            assert_eq!(parse(bad), None, "{bad}");
            for solve in [part_one, part_one_naive, part_two, part_two_naive] {
                assert_eq!(solve(bad), None, "{bad}");
            }
        }
        // Part one: a value beyond u64 is unsupported; part two: such a press does nothing.
        let input = "[100000000000] [*100000000000]";
        assert_eq!(part_one(input), None);
        assert_eq!(part_one_naive(input), None);
        let input = "[1] [1->1111111111111111111111111]";
        assert_eq!(part_one(input), None);
        assert_eq!(part_two(input), Some(1 + 11 + 111 + 1111));
        assert_eq!(part_two_naive(input), part_two(input));
        // A sum beyond u64 is unsupported too.
        let input = "[9999999999999999999] [/2] [bksp]";
        assert_eq!(part_one(input), None);
        assert_eq!(part_one_naive(input), None);
    }

    #[test]
    fn test_part_two_edge_cases() {
        // No buttons, or no-op buttons: only 0.
        for input in ["", "[bksp]", "[*5] [/3]", "[0->0]"] {
            assert_eq!(part_two(input), Some(0), "{input}");
            assert_eq!(part_two_naive(input), Some(0), "{input}");
            assert_eq!(part_one(input), Some(0), "{input}");
        }
        // Every value 0..=9999: append each digit.
        let digits = "[0] [1] [2] [3] [4] [5] [6] [7] [8] [9]";
        assert_eq!(part_two(digits), Some((0..=SCREEN_MAX).sum()));
        // A press past four digits does nothing: [1] [*2] reaches 1, 11, 111, 1111 and all
        // doublings that stay within four digits.
        let mut expected = HashSet::new();
        let mut todo = vec![0u64];
        while let Some(v) = todo.pop() {
            if v <= SCREEN_MAX && expected.insert(v) {
                todo.extend([v * 10 + 1, v * 2]);
            }
        }
        assert_eq!(part_two("[1] [*2]"), Some(expected.iter().sum()));
        let input = "[12345] [7] [*100000000000000] [oct]";
        assert_eq!(part_two(input), part_two_naive(input));
        assert_eq!(part_two(input), Some(75_019)); // value from an independent Python script
    }
}
