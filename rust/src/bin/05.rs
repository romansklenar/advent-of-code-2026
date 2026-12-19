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
