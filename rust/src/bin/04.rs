//! Day 4: Perilous Pier. Algorithm and measurements: `docs/day04.md`.
//!
//! Both parts use the shared reference algorithm (`../docs/algorithms.md`): try the periods
//! p = 1, 2, … and check each one residue class by residue class.

advent_of_code::solution!(4);

/// The barcodes: words separated by any whitespace (blank lines and `\r\n` need no care). A
/// character other than the six colours `roygbv` and `?` is malformed (`None`).
fn barcodes(input: &str) -> Option<Vec<&[u8]>> {
    input
        .split_whitespace()
        .map(|word| {
            let barcode = word.as_bytes();
            barcode
                .iter()
                .all(|c| b"roygbv?".contains(c))
                .then_some(barcode)
        })
        .collect()
}

/// Does period `p` fit, i.e. does every residue class `i mod p` hold at most one known colour
/// (`?` matches anything)? Walks one class at a time (`offset`, `offset + p`, …) and stops at the
/// first conflict, which a wrong `p` usually hits within the first classes.
fn fits_by_class(barcode: &[u8], p: usize) -> bool {
    (0..p).all(|offset| {
        let mut first = None; // the class's first known colour
        barcode[offset..]
            .iter()
            .step_by(p)
            .all(|&c| c == b'?' || *first.get_or_insert(c) == c)
    })
}

/// The shortest instruction list for one barcode: the smallest fitting period. The barcode's own
/// length always fits. O(n · answer) in the worst case.
fn period(barcode: &[u8]) -> usize {
    (1..barcode.len())
        .find(|&p| fits_by_class(barcode, p))
        .unwrap_or(barcode.len())
}

/// The sum of the shortest periods of the barcodes (an empty input sums to 0).
pub fn part_one(input: &str) -> Option<u64> {
    let total = barcodes(input)?.iter().map(|b| period(b) as u64).sum();
    Some(total)
}

/// The shortest period of all barcodes joined into one; `None` without any barcode.
pub fn part_two(input: &str) -> Option<u64> {
    let joined = barcodes(input)?.concat();
    if joined.is_empty() {
        return None;
    }
    Some(period(&joined) as u64)
}

/// Straightforward period, kept as the test oracle: for p = 1, 2, … walk the barcode once,
/// remembering the first known colour of each class `i % p` in a scratch array. Each class is
/// compared with its first *known* colour, not its first position (which may be a `?`).
fn period_naive(barcode: &[u8]) -> usize {
    (1..)
        .find(|&p| {
            let mut first = vec![None; p];
            barcode
                .iter()
                .enumerate()
                .all(|(i, &c)| c == b'?' || *first[i % p].get_or_insert(c) == c)
        })
        .expect("the barcode's length always fits")
}

pub fn part_one_naive(input: &str) -> Option<u64> {
    let total = barcodes(input)?
        .iter()
        .map(|b| period_naive(b) as u64)
        .sum();
    Some(total)
}

pub fn part_two_naive(input: &str) -> Option<u64> {
    let joined = barcodes(input)?.concat();
    (!joined.is_empty()).then(|| period_naive(&joined) as u64)
}

/// The fastest Rust version, for the "best per language" benchmark (`docs/day04.md`, "Best
/// variant"): part one as bit planes with tables of shift multiples, part two a strided prefix
/// filter plus a chunked full check. Lines end at `\n` only (`\r` is ignored).
pub mod best {
    /// Barcodes up to this length fit the bit planes (one `u64` each); longer ones use the
    /// reference's class-by-class check.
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
    /// at `\n` its period is added. Only `\r` is ignored (anywhere in a line); spaces, tabs and any
    /// other byte are invalid (the reference splits at any whitespace).
    pub fn part_one_best(input: &str) -> Option<u64> {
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
                super::period(&line)
            }
        }
    }

    /// Colour codes of the whole document as one barcode (`?` = 0), line breaks dropped; `None` for
    /// an unknown byte. One `CODE` lookup per byte, as in `part_one_best`.
    pub fn flatten(input: &str) -> Option<Vec<u8>> {
        let mut codes = Vec::with_capacity(input.len());
        for &c in input.as_bytes() {
            let code = CODE[c as usize];
            if code <= MAX_COLOUR {
                codes.push(code);
            } else if code == INVALID {
                return None;
            }
        }
        Some(codes)
    }

    /// How many residue classes `classes_fit` tries before the full check (chosen by benchmark).
    const PREFIX_CLASSES: usize = 4;

    /// Cheap rejection: `true` when the first `classes` residue classes of period `p` each hold at
    /// most one colour. Walks one class at a time (stride `p`) and stops at the first conflict;
    /// for a wrong `p` that is usually within a few positions of class 0.
    pub fn classes_fit(codes: &[u8], p: usize, classes: usize) -> bool {
        (0..p.min(classes)).all(|start| {
            let mut colour = 0;
            codes[start..].iter().step_by(p).all(|&c| {
                if colour == 0 {
                    colour = c;
                }
                c == 0 || c == colour
            })
        })
    }

    /// Full check of period `p`: walk the barcode in chunks of `p` positions, so position `j` of every
    /// chunk is class `j`. `slots[j]` holds the colour of class `j` so far (0 = none yet; reused buffer,
    /// no allocation per call once it is large enough). The inner loop has no branches, so the
    /// compiler can vectorise it; the only branch is the early exit after each chunk.
    pub fn period_fits(codes: &[u8], p: usize, slots: &mut Vec<u8>) -> bool {
        let (first, rest) = codes.split_at(p.min(codes.len()));
        slots.clear();
        slots.extend_from_slice(first);
        rest.chunks(p).all(|chunk| {
            let mut conflict = false;
            for (slot, &c) in slots.iter_mut().zip(chunk) {
                conflict |= (c != 0) & (*slot != 0) & (c != *slot);
                *slot = if *slot == 0 { c } else { *slot };
            }
            !conflict
        })
    }

    /// Optimised version of part two: flatten once, then try `p = 1, 2, …`; each candidate first
    /// passes the cheap `classes_fit` filter, only the survivors get the full `period_fits` check.
    pub fn part_two_best(input: &str) -> Option<u64> {
        let codes = flatten(input)?;
        if codes.is_empty() {
            return Some(0);
        }
        let mut slots = Vec::new();
        let p = (1..=codes.len())
            .find(|&p| classes_fit(&codes, p, PREFIX_CLASSES) && period_fits(&codes, p, &mut slots))
            .unwrap_or(1);
        Some(p as u64)
    }

    #[cfg(test)]
    mod tests {
        use super::super::{part_one_naive, part_two_naive, period_naive};
        use super::*;
        use advent_of_code::rng::XorShift;

        /// Deterministic pseudo-random barcode. `colours` limits the alphabet (fewer colours = fewer
        /// conflicts), `unknown` is the chance of `?` in percent.
        fn barcode(rng: &mut XorShift, len: usize, colours: usize, unknown: usize) -> String {
            (0..len)
                .map(|_| {
                    if rng.below(100) < unknown {
                        '?'
                    } else {
                        b"roygbv"[rng.below(colours)] as char
                    }
                })
                .collect()
        }

        #[test]
        fn test_part_one() {
            let input = advent_of_code::template::read_file("examples", super::super::DAY);
            assert_eq!(part_one_best(&input), Some(16));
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
                assert_eq!(period_naive(barcode.as_bytes()), expected, "{barcode}");
                let planes = Planes::parse(barcode.as_bytes()).unwrap();
                assert_eq!(planes.min_period(), expected, "{barcode}");
            }
        }

        #[test]
        fn test_planes_match_naive_on_generated_barcodes() {
            let mut rng = XorShift(4);
            for len in 1..=MAX_LEN {
                for colours in [1, 2, 3, 6] {
                    for unknown in [0, 30, 70, 95] {
                        let barcode = barcode(&mut rng, len, colours, unknown);
                        let planes = Planes::parse(barcode.as_bytes()).unwrap();
                        assert_eq!(
                            planes.min_period(),
                            period_naive(barcode.as_bytes()),
                            "{barcode}"
                        );
                    }
                }
            }
        }

        #[test]
        fn test_part_one_matches_naive_on_generated_input() {
            // Lengths 1..=100: across the 8-position table and the 64-position fallback.
            let mut rng = XorShift(2026);
            let mut input = String::new();
            for len in (1..=100).chain([63, 64, 65]) {
                for unknown in [0, 50, 90] {
                    input += &barcode(&mut rng, len, 2, unknown);
                    input.push('\n');
                }
            }
            let expected = part_one_naive(&input);
            assert!(expected.is_some());
            assert_eq!(part_one_best(&input), expected);
        }

        #[test]
        fn test_long_barcodes_use_fallback() {
            // 65+ positions do not fit the planes: `parse` refuses, `part_one_best` falls back.
            let long = "rg".repeat(40) + "b";
            assert!(Planes::parse(long.as_bytes()).is_none());
            assert_eq!(period_naive(long.as_bytes()), 81);
            assert_eq!(part_one_best(&long), Some(81));
            assert_eq!(part_one_best(&(long.clone() + "\r\n?\n")), Some(82));
            assert_eq!(part_one_best(&"rgb".repeat(30)), Some(3));
        }

        #[test]
        fn test_input_shape() {
            assert_eq!(part_one_best(""), Some(0));
            assert_eq!(part_one_best("\n\n"), Some(0));
            assert_eq!(part_one_best("rg\r\n?rv\r\n"), Some(4)); // Windows line endings
            assert_eq!(part_one_best("rg\n\n?rv"), Some(4)); // blank line, no trailing newline
            assert_eq!(part_one_naive("rg\r\n\n?rv"), Some(4));
        }

        #[test]
        fn test_part_one_rejects_unknown_colours() {
            assert_eq!(part_one_naive("rx?"), None);
            assert_eq!(part_one_best("rx?"), None);
            assert_eq!(part_one_best("rgb\nR"), None); // upper case
        }

        #[test]
        fn test_whitespace() {
            // Unlike the reference, spaces and tabs are malformed and `\r` is ignored anywhere.
            for (input, expected) in [
                (" rg ", None),
                ("rg\t", None),
                ("rg\n \nr", None),
                ("r\rg", Some(2)),
                ("rg\r\nrr\r\n\r\n\r", Some(2 + 1)),
                ("\n\nrg\n", Some(2)),
            ] {
                assert_eq!(part_one_best(input), expected, "{input:?}");
            }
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
            let input = advent_of_code::template::read_file_part("examples", super::super::DAY, 2);
            assert_eq!(part_two_naive(&input), Some(16));
            assert_eq!(part_two_best(&input), Some(16));
            // Part one of the same file: the lines as separate barcodes.
            assert_eq!(part_one_best(&input), part_one_naive(&input));
        }

        /// Asserts that best and the naive twin of part two give `expected`.
        fn check_part_two(input: &str, expected: Option<u64>) {
            assert_eq!(part_two_naive(input), expected, "naive: {input:?}");
            assert_eq!(part_two_best(input), expected, "best: {input:?}");
        }

        #[test]
        fn test_part_two_edge_cases() {
            // Where the contracts differ: an empty document needs 0 instructions here (the
            // reference: no barcode, `None`) and a space is not a line break.
            assert_eq!(part_two_best(""), Some(0));
            assert_eq!(part_two_best("\n\n"), Some(0));
            assert_eq!(part_two_best("rg b"), None);
            check_part_two("???\n??", Some(1)); // all illegible
            check_part_two("r", Some(1));
            check_part_two("rr\nr\n?r", Some(1)); // one colour only
            check_part_two("rg\nrg\nr", Some(2)); // the period runs across line breaks
            check_part_two("r?\n?g", Some(2)); // only shift 3 conflicts: p = 1 fails, p = 2 works
            check_part_two("rg\r\nrg\r\n", Some(2)); // Windows line endings
            check_part_two("rgb\nrx", None); // unknown colour
            // Only the first and the last position are known: shift 99 is the only bad one,
            // so every divisor of 99 fails and 2 (no multiple equals 99) is the answer.
            check_part_two(&format!("r{}g", "?".repeat(98)), Some(2));
            // Every residue class mod 7 has a different colour or `?`: the answer is the period.
            check_part_two(&"rgbyov?".repeat(30), Some(7));
        }

        /// Straightforward reference: does period `p` fit? (No early exit, no filter.)
        fn fits_reference(codes: &[u8], p: usize) -> bool {
            let mut slots = vec![0; p];
            codes.iter().enumerate().all(|(i, &c)| {
                let slot = &mut slots[i % p];
                if *slot == 0 {
                    *slot = c;
                }
                c == 0 || c == *slot
            })
        }

        #[test]
        fn test_period_checks_match_reference_for_every_p() {
            // `period_fits` must be right for *every* `p`, not just the answer: in `part_two_best` the
            // `classes_fit` filter would hide its mistakes on wrong `p`.
            let mut rng = XorShift(42);
            let mut slots = Vec::new();
            for len in [1, 2, 5, 31, 64, 65, 100] {
                for unknown in [0, 60, 95] {
                    let text = barcode(&mut rng, len, 3, unknown);
                    let codes = flatten(&text).unwrap();
                    for p in 1..=len {
                        let expected = fits_reference(&codes, p);
                        assert_eq!(period_fits(&codes, p, &mut slots), expected, "{text} p={p}");
                        if expected {
                            assert!(classes_fit(&codes, p, PREFIX_CLASSES), "{text} p={p}");
                        }
                        assert_eq!(classes_fit(&codes, p, p), expected, "{text} p={p}");
                    }
                }
            }
        }

        /// A document whose single barcode repeats a random base of `period` colours, with `?` in
        /// `unknown` percent of positions, cut into lines of 1–8 characters.
        fn periodic_document(
            rng: &mut XorShift,
            len: usize,
            period: usize,
            unknown: usize,
        ) -> String {
            let base = barcode(rng, period, 6, 0).into_bytes();
            let mask = barcode(rng, len, 1, unknown).into_bytes();
            let mut text = String::new();
            let (mut line, mut line_len) = (0, 1 + rng.below(8));
            for i in 0..len {
                text.push(if mask[i] == b'?' {
                    '?'
                } else {
                    base[i % period] as char
                });
                line += 1;
                if line == line_len || i + 1 == len {
                    text.push('\n');
                    (line, line_len) = (0, 1 + rng.below(8));
                }
            }
            text
        }

        #[test]
        fn test_part_two_matches_naive_on_generated_input() {
            let mut rng = XorShift(2026);
            for len in [1, 7, 64, 200, 1000] {
                for unknown in [0, 50, 90, 99] {
                    // Random barcodes (answer usually close to the length) …
                    let text = barcode(&mut rng, len, 6, unknown);
                    assert_eq!(part_two_best(&text), part_two_naive(&text), "{text}");
                    // … and periodic ones (answer at most `period`, often smaller with many `?`).
                    for period in [1, 3, 10, 37] {
                        let text = periodic_document(&mut rng, len, period, unknown);
                        let expected = part_two_naive(&text);
                        assert!(expected.unwrap() <= period as u64, "{text}");
                        assert_eq!(part_two_best(&text), expected, "{text}");
                    }
                }
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use advent_of_code::rng::XorShift;

    /// Deterministic pseudo-random barcode. `colours` limits the alphabet (fewer colours = fewer
    /// conflicts), `unknown` is the chance of `?` in percent.
    fn barcode(rng: &mut XorShift, len: usize, colours: usize, unknown: usize) -> String {
        (0..len)
            .map(|_| {
                if rng.below(100) < unknown {
                    '?'
                } else {
                    b"roygbv"[rng.below(colours)] as char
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
    fn test_part_two() {
        let input = advent_of_code::template::read_file_part("examples", DAY, 2);
        assert_eq!(part_two_naive(&input), Some(16));
        assert_eq!(part_two(&input), Some(16));
        // Part one of the same file: the lines as separate barcodes.
        assert_eq!(part_one(&input), part_one_naive(&input));
    }

    #[test]
    fn test_period_examples() {
        for (barcode, expected) in [
            ("rgbrgbrgbr", 3),
            ("?rv", 2),
            ("o??v???y", 5),
            ("??bg?v??", 4),
            ("??b?????", 1),
            ("???", 1),
            ("r", 1),
            // Neighbours never conflict, but r and g in the same class for p = 1 do.
            ("r?g", 3),
            ("rr", 1),
            ("rg", 2),
        ] {
            assert_eq!(period(barcode.as_bytes()), expected, "{barcode}");
            assert_eq!(period_naive(barcode.as_bytes()), expected, "{barcode}");
        }
    }

    #[test]
    fn test_input_shape() {
        // An empty sum is 0; part two has no barcode to look at.
        for input in ["", "\n\n", " \r\n"] {
            assert_eq!(part_one(input), Some(0), "{input:?}");
            assert_eq!(part_one_naive(input), Some(0), "{input:?}");
            assert_eq!(part_two(input), None, "{input:?}");
            assert_eq!(part_two_naive(input), None, "{input:?}");
        }
        // Any whitespace separates barcodes.
        assert_eq!(part_one("rg\r\n?rv\r\n"), Some(4));
        assert_eq!(part_one("rg ?rv"), Some(4));
        assert_eq!(part_one("rg\n\n?rv"), Some(4));
        // Unknown colours.
        for bad in ["rx?", "rgb\nR", "r-g"] {
            for solve in [part_one, part_one_naive, part_two, part_two_naive] {
                assert_eq!(solve(bad), None, "{bad:?}");
            }
        }
    }

    #[test]
    fn test_part_two_edge_cases() {
        for (input, expected) in [
            ("???\n??", 1), // all illegible
            ("rr\nr\n?r", 1),
            ("rg\nrg\nr", 2), // the period runs across line breaks
            ("r?\n?g", 2),    // only distance 3 conflicts: p = 1 fails, p = 2 works
            ("rg\r\nrg\r\n", 2),
        ] {
            assert_eq!(part_two(input), Some(expected), "{input:?}");
            assert_eq!(part_two_naive(input), Some(expected), "{input:?}");
        }
        // Only the first and the last position are known (distance 99): every divisor of 99
        // fails and 2 is the answer.
        assert_eq!(part_two(&format!("r{}g", "?".repeat(98))), Some(2));
        assert_eq!(part_two(&"rgbyov?".repeat(30)), Some(7));
    }

    #[test]
    fn test_reference_matches_naive_on_generated_barcodes() {
        let mut rng = XorShift(4);
        let (mut document, mut short_document) = (String::new(), String::new());
        for len in 1..=100 {
            for colours in [1, 2, 3, 6] {
                for unknown in [0, 30, 70, 95] {
                    let barcode = barcode(&mut rng, len, colours, unknown);
                    let bytes = barcode.as_bytes();
                    assert_eq!(period(bytes), period_naive(bytes), "{barcode}");
                    document += &barcode;
                    document.push('\n');
                    if len <= 12 {
                        short_document += &barcode;
                        short_document.push('\n');
                    }
                }
            }
        }
        assert_eq!(part_one(&document), part_one_naive(&document));
        // Part two is O(n · answer) on random text: the short barcodes only, for test speed.
        assert_eq!(part_two(&short_document), part_two_naive(&short_document));
    }

    /// A document whose single barcode repeats a random base of `period` colours, with `?` in
    /// `unknown` percent of positions, cut into lines of 1–8 characters.
    fn periodic_document(rng: &mut XorShift, len: usize, period: usize, unknown: usize) -> String {
        let base = barcode(rng, period, 6, 0).into_bytes();
        let mut text = String::new();
        let (mut line, mut line_len) = (0, 1 + rng.below(8));
        for i in 0..len {
            text.push(if rng.below(100) < unknown {
                '?'
            } else {
                base[i % period] as char
            });
            line += 1;
            if line == line_len || i + 1 == len {
                text.push('\n');
                (line, line_len) = (0, 1 + rng.below(8));
            }
        }
        text
    }

    #[test]
    fn test_part_two_matches_naive_on_periodic_documents() {
        let mut rng = XorShift(2026);
        for len in [1, 7, 64, 200, 1000] {
            for unknown in [0, 50, 90, 99] {
                for period in [1, 3, 10, 37] {
                    let text = periodic_document(&mut rng, len, period, unknown);
                    let expected = part_two_naive(&text);
                    assert!(expected.unwrap() <= period as u64, "{text}");
                    assert_eq!(part_two(&text), expected, "{text}");
                }
            }
        }
    }
}
