//! Day 4: Perilous Pier. Algorithm, optimisations and measurements: `docs/day04.md`.

advent_of_code::solution!(4);

/// Shortest instruction count for one barcode: the smallest period `p` such that every residue
/// class `i mod p` has at most one known colour (`?` matches anything). Always at least 1.
/// Straightforward version: try every `p`, walk every residue class with `step_by`.
pub fn min_period_naive(barcode: &[u8]) -> usize {
    (1..=barcode.len().max(1))
        .find(|&period| {
            (0..period).all(|start| {
                let mut known = None;
                barcode[start..].iter().step_by(period).all(|&c| {
                    c == b'?'
                        || match known {
                            None => {
                                known = Some(c);
                                true
                            }
                            Some(k) => k == c,
                        }
                })
            })
        })
        .unwrap_or(1)
}

/// Straightforward version: trim and validate each line, then `min_period_naive`. Kept for tests
/// and benchmarks.
pub fn part_one_naive(input: &str) -> Option<u64> {
    let mut total = 0;
    for line in input.lines().map(str::trim).filter(|l| !l.is_empty()) {
        if !line.bytes().all(|c| b"roygbv?".contains(&c)) {
            return None;
        }
        total += min_period_naive(line.as_bytes()) as u64;
    }
    Some(total)
}

/// Barcodes up to this length fit the bit planes (one `u64` each); longer ones use the naive code.
const MAX_LEN: usize = 64;
/// Largest colour code in `CODE`; bigger values are the markers below.
const MAX_COLOUR: u8 = 6;
/// `CODE` value of `\n`: the barcode ends here.
const NEWLINE: u8 = 0x80;
/// `CODE` value of `\r`: ignored (Windows line endings).
const SKIP: u8 = 0x40;
/// `CODE` value of every other byte.
const INVALID: u8 = u8::MAX;

/// Maps an input byte to a 3-bit colour code (r=1 … v=6), `?` to 0, line-ending bytes to
/// `NEWLINE` / `SKIP` and anything else to `INVALID`: one table lookup classifies every byte.
const CODE: [u8; 256] = {
    let mut table = [INVALID; 256];
    table[b'?' as usize] = 0;
    table[b'\n' as usize] = NEWLINE;
    table[b'\r' as usize] = SKIP;
    let letters = *b"roygbv";
    let mut i = 0;
    while i < letters.len() {
        table[letters[i] as usize] = i as u8 + 1;
        i += 1;
    }
    table
};

/// `MULTIPLES[p]`: bit `k` set for every multiple `k = p, 2p, …` below 64 (`MULTIPLES[0]` unused).
const MULTIPLES: [u64; 65] = {
    let mut table = [0; 65];
    let mut p = 1;
    while p <= 64 {
        let mut k = p;
        while k < 64 {
            table[p] |= 1 << k;
            k += p;
        }
        p += 1;
    }
    table
};

/// `MIN_PERIOD[bad]`: the smallest `p` with no multiple in the bad-shift mask `bad`, for every
/// mask of shifts 1..=7 (barcodes of at most 8 positions).
const MIN_PERIOD: [u8; 256] = {
    let mut table = [0; 256];
    let mut bad = 0;
    while bad < 256 {
        let mut p = 1;
        while bad as u64 & MULTIPLES[p] != 0 {
            p += 1;
        }
        table[bad] = p as u8;
        bad += 1;
    }
    table
};

/// A barcode of up to 64 positions as bit planes: bit `i` of `known` = position `i` is a colour,
/// bit `i` of `planes[b]` = bit `b` of that colour's code.
#[derive(Default, Clone, Copy)]
pub struct Planes {
    len: usize,
    known: u64,
    planes: [u64; 3],
}

impl Planes {
    /// Parses one barcode; `None` for an unknown byte or more than `MAX_LEN` positions.
    pub fn parse(barcode: &[u8]) -> Option<Self> {
        if barcode.len() > MAX_LEN {
            return None;
        }
        let mut planes = Self::default();
        for &c in barcode {
            let code = CODE[c as usize];
            if code > MAX_COLOUR {
                return None;
            }
            planes.push(code);
        }
        Some(planes)
    }

    /// Appends the colour code of one position (0 = `?`); branch-free.
    fn push(&mut self, code: u8) {
        let bit = 1 << self.len;
        let code = u64::from(code);
        self.known |= u64::from(code != 0) * bit;
        self.planes[0] |= (code & 1) * bit;
        self.planes[1] |= (code >> 1 & 1) * bit;
        self.planes[2] |= (code >> 2) * bit;
        self.len += 1;
    }

    /// Bit `k` set = shift `k` is *bad*: some positions `i` and `i + k` hold two different known
    /// colours. All positions are compared at once: shift the planes by `k` and XOR them.
    fn bad_shifts(&self) -> u64 {
        let [a, b, c] = self.planes;
        let mut bad = 0;
        for k in 1..self.len {
            let both_known = self.known & self.known >> k;
            let differ = (a ^ a >> k) | (b ^ b >> k) | (c ^ c >> k);
            bad |= u64::from(both_known & differ != 0) << k;
        }
        bad
    }

    /// Period `p` works when no multiple of `p` is a bad shift: positions in the same residue
    /// class are exactly a multiple of `p` apart. `p = len` always works.
    pub fn min_period(&self) -> usize {
        // At most one known colour (`known` has at most one bit set): any period works.
        if self.known & self.known.wrapping_sub(1) == 0 {
            return 1;
        }
        let bad = self.bad_shifts();
        if bad < 256 {
            // Barcodes of at most 8 positions: one table lookup.
            return MIN_PERIOD[bad as usize] as usize;
        }
        (1..=self.len)
            .find(|&p| bad & MULTIPLES[p] == 0)
            .unwrap_or(1)
    }
}

/// Optimised version: a single pass over the bytes builds the bit planes of the current barcode;
/// at `\n` its period is added. Differences from `part_one_naive`: only `\r` is ignored (spaces
/// are not trimmed), and it is ignored anywhere in a line.
pub fn part_one(input: &str) -> Option<u64> {
    let bytes = input.as_bytes();
    let mut total = 0;
    let mut planes = Planes::default();
    let mut start = 0;
    for (i, &c) in bytes.iter().enumerate() {
        let code = CODE[c as usize];
        if code <= MAX_COLOUR {
            if planes.len < MAX_LEN {
                planes.push(code);
            } else {
                planes.len += 1; // too long for the planes; `period` falls back
            }
        } else if code == NEWLINE {
            total += period(&planes, &bytes[start..i]);
            planes = Planes::default();
            start = i + 1;
        } else if code != SKIP {
            return None;
        }
    }
    total += period(&planes, &bytes[start..]);
    Some(total as u64)
}

/// Period of one finished barcode (0 for an empty line); `line` is only read when it is too long
/// for the bit planes.
fn period(planes: &Planes, line: &[u8]) -> usize {
    match planes.len {
        0 => 0,
        1..=MAX_LEN => planes.min_period(),
        _ => {
            let line: Vec<u8> = line.iter().copied().filter(|&c| c != b'\r').collect();
            min_period_naive(&line)
        }
    }
}

pub fn part_two(_input: &str) -> Option<u64> {
    None
}

#[cfg(test)]
mod tests {
    use super::*;

    /// Deterministic pseudo-random barcode (no `rand` dependency): a 64-bit LCG.
    /// `colours` limits the alphabet (fewer colours = fewer conflicts), `unknown` is the
    /// chance of `?` in percent.
    fn barcode(seed: &mut u64, len: usize, colours: usize, unknown: u64) -> String {
        (0..len)
            .map(|_| {
                *seed = seed
                    .wrapping_mul(6_364_136_223_846_793_005)
                    .wrapping_add(1_442_695_040_888_963_407);
                let r = *seed >> 33;
                if r % 100 < unknown {
                    '?'
                } else {
                    b"roygbv"[(r / 100) as usize % colours] as char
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
    fn test_min_period_examples() {
        for (barcode, expected) in [
            ("rgbrgbrgbr", 3),
            ("?rv", 2),
            ("o??v???y", 5),
            ("??bg?v??", 4),
            ("??b?????", 1),
            ("???", 1),
            ("r", 1),
            // Shift 1 is clean (a `?` next to every colour), only shift 2 conflicts, and that
            // kills period 1 too: every multiple of `p` must be checked, not just `p`.
            ("r?g", 3),
            ("rr", 1),
            ("rg", 2),
        ] {
            assert_eq!(min_period_naive(barcode.as_bytes()), expected, "{barcode}");
            let planes = Planes::parse(barcode.as_bytes()).unwrap();
            assert_eq!(planes.min_period(), expected, "{barcode}");
        }
    }

    #[test]
    fn test_planes_match_naive_on_generated_barcodes() {
        let mut seed = 4;
        for len in 1..=MAX_LEN {
            for colours in [1, 2, 3, 6] {
                for unknown in [0, 30, 70, 95] {
                    let barcode = barcode(&mut seed, len, colours, unknown);
                    let planes = Planes::parse(barcode.as_bytes()).unwrap();
                    assert_eq!(
                        planes.min_period(),
                        min_period_naive(barcode.as_bytes()),
                        "{barcode}"
                    );
                }
            }
        }
    }

    #[test]
    fn test_part_one_matches_naive_on_generated_input() {
        // Lengths 1..=100: across the 8-position table and the 64-position fallback.
        let mut seed = 2026;
        let mut input = String::new();
        for len in (1..=100).chain([63, 64, 65]) {
            for unknown in [0, 50, 90] {
                input += &barcode(&mut seed, len, 2, unknown);
                input.push('\n');
            }
        }
        let expected = part_one_naive(&input);
        assert!(expected.is_some());
        assert_eq!(part_one(&input), expected);
    }

    #[test]
    fn test_long_barcodes_use_fallback() {
        // 65+ positions do not fit the planes: `parse` refuses, `part_one` falls back.
        let long = "rg".repeat(40) + "b";
        assert!(Planes::parse(long.as_bytes()).is_none());
        assert_eq!(min_period_naive(long.as_bytes()), 81);
        assert_eq!(part_one(&long), Some(81));
        assert_eq!(part_one(&(long.clone() + "\r\n?\n")), Some(82));
        assert_eq!(part_one(&"rgb".repeat(30)), Some(3));
    }

    #[test]
    fn test_input_shape() {
        assert_eq!(part_one(""), Some(0));
        assert_eq!(part_one("\n\n"), Some(0));
        assert_eq!(part_one("rg\r\n?rv\r\n"), Some(4)); // Windows line endings
        assert_eq!(part_one("rg\n\n?rv"), Some(4)); // blank line, no trailing newline
        assert_eq!(part_one_naive("rg\r\n\n?rv"), Some(4));
    }

    #[test]
    fn test_part_one_rejects_unknown_colours() {
        assert_eq!(part_one_naive("rx?"), None);
        assert_eq!(part_one("rx?"), None);
        assert_eq!(part_one("rgb\nR"), None); // upper case
    }

    #[test]
    fn test_whitespace_differs_from_naive() {
        // Known differences: the naive version trims spaces, the optimised one rejects them;
        // the optimised one ignores `\r` anywhere, the naive one only at the end of a line.
        assert_eq!(part_one_naive(" rg "), Some(2));
        assert_eq!(part_one(" rg "), None);
        assert_eq!(part_one_naive("r\rg"), None);
        assert_eq!(part_one("r\rg"), Some(2));
    }

    #[test]
    fn test_tables() {
        assert_eq!(MULTIPLES[1], !1); // every shift 1..=63
        assert_eq!(MULTIPLES[3] & 0x3ff, 0b10_0100_1000); // 3, 6, 9
        assert_eq!(MULTIPLES[32], 1 << 32);
        assert_eq!(MULTIPLES[64], 0);
        assert_eq!(MIN_PERIOD[0], 1); // no bad shift
        assert_eq!(MIN_PERIOD[0b100], 3); // shift 2 bad: kills p = 1 and 2
        assert_eq!(MIN_PERIOD[0b1000_0000], 2); // shift 7 bad: kills p = 1 (and 7)
        assert_eq!(MIN_PERIOD[0b1111_1110], 8); // every shift bad
        assert_eq!(CODE[b'?' as usize], 0);
        assert_eq!(CODE[b'v' as usize], 6);
        assert_eq!(CODE[b'x' as usize], INVALID);
    }

    #[test]
    fn test_part_two() {
        let result = part_two(&advent_of_code::template::read_file("examples", DAY));
        assert_eq!(result, None);
    }
}
