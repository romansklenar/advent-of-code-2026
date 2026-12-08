//! Day 8: Word Pass. Algorithm, optimisations and measurements: `docs/day08.md`.

advent_of_code::solution!(8);

/// Seed and password window (`start` is 1-based, as in the puzzle).
pub struct Params<'a> {
    pub seed: &'a [u8],
    pub start: u64,
    pub length: usize,
}

/// The three `key: value` lines in any order; blank lines are skipped. `None` for any other
/// line or a missing or invalid value.
pub fn parse(input: &str) -> Option<Params<'_>> {
    let mut seed = None;
    let mut start = None;
    let mut length = None;
    for line in input.lines() {
        // Blank lines are skipped; checked only for lines without `:`, so the common case
        // pays nothing for it.
        let Some((key, value)) = line.split_once(':') else {
            if line.trim().is_empty() {
                continue;
            }
            return None;
        };
        let value = value.trim();
        match key.trim() {
            "Seed" => seed = Some(value.as_bytes()),
            "Password start" => start = Some(value.parse().ok()?),
            "Password length" => length = Some(value.parse().ok()?),
            _ => return None,
        }
    }
    let params = Params {
        seed: seed.filter(|s| !s.is_empty())?,
        start: start.filter(|&s| s >= 1)?,
        length: length?,
    };
    Some(params)
}

// --- Naive version: build the whole string -------------------------------------------------

/// Extends the seed until it has at least `min_len` letters. Step `n` (1-based) appends the
/// `n` letters starting at the `n`-th letter, reversed.
pub fn extend_naive(seed: &[u8], min_len: usize) -> Option<Vec<u8>> {
    let mut text = seed.to_vec();
    let mut step = 1;
    while text.len() < min_len {
        let from = step - 1;
        let to = from + step;
        if to > text.len() {
            return None; // the seed is too short to ever take this step
        }
        for i in (from..to).rev() {
            text.push(text[i]);
        }
        step += 1;
    }
    Some(text)
}

/// The first, straightforward solution (kept as the reference for tests and the benchmark).
pub fn part_one_naive(input: &str) -> Option<String> {
    let params = parse(input)?;
    let begin = usize::try_from(params.start - 1).ok()?;
    let end = begin.checked_add(params.length)?;
    let text = extend_naive(params.seed, end)?;
    String::from_utf8(text[begin..end].to_vec()).ok()
}

// --- Building the string, faster -------------------------------------------------------------

/// `T(k) = 1 + 2 + … + k`: how many letters steps 1..=k append together.
fn triangle(k: u64) -> u128 {
    let k = u128::from(k);
    k * (k + 1) / 2
}

/// The largest `k` with `T(k) <= q`, i.e. how many whole steps fit into `q` appended letters.
/// Exact integer maths: `T(k) <= q  ⇔  (2k + 1)² <= 8q + 1`, so `k = (⌊√(8q + 1)⌋ − 1) / 2`.
/// `8q + 1` does not fit into `u64` for `q` near `u64::MAX`, hence `u128`.
pub fn full_steps(q: u64) -> u64 {
    let root = (8 * u128::from(q) + 1).isqrt();
    ((root - 1) / 2) as u64
}

/// Exact length after the steps needed to reach `min_len` letters (the naive loop's final
/// length): `seed + T(k)` for the smallest `k` with `seed + T(k) >= min_len`.
fn final_len(seed_len: usize, min_len: usize) -> usize {
    if min_len <= seed_len {
        return seed_len;
    }
    let q = (min_len - seed_len) as u64; // letters that must be appended
    let mut k = full_steps(q);
    if triangle(k) < u128::from(q) {
        k += 1;
    }
    seed_len + triangle(k) as usize
}

/// Like [`extend_naive`], but allocates the exact final length up front (no reallocations).
pub fn extend_prealloc(seed: &[u8], min_len: usize) -> Option<Vec<u8>> {
    let mut text = Vec::with_capacity(final_len(seed.len(), min_len));
    text.extend_from_slice(seed);
    let mut step = 1;
    while text.len() < min_len {
        let from = step - 1;
        let to = from + step;
        if to > text.len() {
            return None;
        }
        for i in (from..to).rev() {
            text.push(text[i]);
        }
        step += 1;
    }
    Some(text)
}

/// Like [`extend_prealloc`], but each step copies the whole block with `extend_from_within`
/// (a `memcpy`) and then reverses the new tail in place, instead of pushing byte by byte.
pub fn extend_within(seed: &[u8], min_len: usize) -> Option<Vec<u8>> {
    let mut text = Vec::with_capacity(final_len(seed.len(), min_len));
    text.extend_from_slice(seed);
    let mut step = 1;
    while text.len() < min_len {
        let from = step - 1;
        let to = from + step;
        let old_len = text.len();
        if to > old_len {
            return None;
        }
        text.extend_from_within(from..to);
        text[old_len..].reverse();
        step += 1;
    }
    Some(text)
}

/// `part_one_naive` with a different string builder (only for the benchmark).
pub fn part_one_with(input: &str, extend: fn(&[u8], usize) -> Option<Vec<u8>>) -> Option<String> {
    let params = parse(input)?;
    let begin = usize::try_from(params.start - 1).ok()?;
    let end = begin.checked_add(params.length)?;
    let text = extend(params.seed, end)?;
    String::from_utf8(text[begin..end].to_vec()).ok()
}

// --- Without building the string: map each position back into the seed ----------------------

/// The letter at 0-based position `pos` of the (infinitely) extended string.
///
/// With seed length `s`, step `n` appends its block at positions `s + T(n−1) .. s + T(n)`.
/// Offset `j` in that block is the copied range `n−1 .. 2n−1` read backwards, i.e. the letter
/// at `(n−1) + (n−1−j) = 2(n−1) − j`. So with `q = pos − s`, `k = n − 1 = full_steps(q)` and
/// `j = q − T(k)`, the letter at `pos` equals the letter at `2k − j`, which is much smaller
/// (about `2√(2·pos)`). Repeat until the position falls into the seed.
///
/// Returns `None` if the string never gets that long (only for a one-letter seed: step 2 would
/// need 3 letters while there are 2).
pub fn letter_at(seed: &[u8], mut pos: u64) -> Option<u8> {
    let s = seed.len() as u64;
    if s == 0 || (s == 1 && pos >= 2) {
        return None;
    }
    while pos >= s {
        let q = pos - s;
        let k = full_steps(q);
        let j = q - triangle(k) as u64;
        pos = 2 * k - j;
    }
    Some(seed[pos as usize])
}

/// The `length` letters starting at 0-based position `begin`, without building the string.
/// Time O(length · hops) with hops ≈ log log begin; memory O(length) for the result only.
pub fn password(seed: &[u8], begin: u64, length: usize) -> Option<Vec<u8>> {
    let end = begin.checked_add(length as u64)?;
    if seed.len() == 1 && end > 2 {
        return None; // like the naive version: the string never gets longer than 2 letters
    }
    // `collect::<Option<Vec<_>>>()` would not know the length up front (8 B, then 16 B).
    let mut letters = Vec::with_capacity(length);
    for pos in begin..end {
        letters.push(letter_at(seed, pos)?);
    }
    Some(letters)
}

pub fn part_one(input: &str) -> Option<String> {
    let params = parse(input)?;
    let letters = password(params.seed, params.start - 1, params.length)?;
    String::from_utf8(letters).ok()
}

// --- Part two: the same password, 10^14 letters further ----------------------------------

/// Part two adds this to the 1-based password start.
pub const OFFSET: u64 = 100_000_000_000_000;

/// A function that reads `length` letters from 0-based position `begin` (for the benchmark and
/// the tests, which swap implementations).
pub type Password = fn(&[u8], u64, usize) -> Option<Vec<u8>>;

/// Parses the input, shifts the start by `offset` and reads the password with `read`.
/// `checked_add`: a start close to `u64::MAX` gives `None` instead of an overflow panic.
pub fn shifted_password(input: &str, offset: u64, read: Password) -> Option<String> {
    let params = parse(input)?;
    let begin = (params.start - 1).checked_add(offset)?;
    String::from_utf8(read(params.seed, begin, params.length)?).ok()
}

/// The straightforward version. Building the string up to position 10^14 would need 100 TB, so
/// even the naive version has to jump back once: a letter at `pos >= s` is a copy of the letter
/// at `2k − j` (see [`letter_at`]), which is below `2√(2·pos)`, about 2.8 · 10^7 here. The block
/// (`k`, `j`) is found by walking the steps one by one (no square root), and the letters are
/// then read from a string built naively up to the largest target (~28 MB for part two).
/// Time and memory O(√begin + length).
pub fn password_naive(seed: &[u8], begin: u64, length: usize) -> Option<Vec<u8>> {
    let s = seed.len() as u64;
    let end = begin.checked_add(length as u64)?;
    if s == 1 && end > 2 {
        return None; // like the other versions: the string never gets longer than 2 letters
    }
    // Walk to the block that contains `begin`: block `k` (step k + 1) starts at `block_start`
    // and has k + 1 letters.
    let (mut k, mut block_start) = (0u64, s);
    let mut targets = Vec::with_capacity(length);
    for pos in begin..end {
        if pos < s {
            targets.push(pos);
            continue;
        }
        while pos > block_start + k {
            block_start += k + 1;
            k += 1;
        }
        let j = pos - block_start;
        targets.push(2 * k - j);
    }
    let Some(&max) = targets.iter().max() else {
        return Some(Vec::new());
    };
    let text = extend_naive(seed, usize::try_from(max + 1).ok()?)?;
    Some(targets.iter().map(|&t| text[t as usize]).collect())
}

/// Reads the letters at positions `begin .. begin + out.len()` into `out`, mapping whole runs
/// instead of single letters. Inside one block, consecutive positions map to consecutive
/// positions in reverse (offset `j` → `2k − j`), so the part of the window that falls into
/// block `k` is a reversed copy of one shorter window: read that window recursively, then
/// reverse it in place.
fn fill_runs(seed: &[u8], begin: u64, out: &mut [u8]) {
    let s = seed.len() as u64;
    let mut pos = begin;
    let mut rest = out;
    while !rest.is_empty() {
        if pos < s {
            // The part inside the seed is copied directly.
            let n = rest.len().min((s - pos) as usize);
            let (head, tail) = rest.split_at_mut(n);
            head.copy_from_slice(&seed[pos as usize..pos as usize + n]);
            (pos, rest) = (pos + n as u64, tail);
            continue;
        }
        let q = pos - s;
        let k = full_steps(q);
        let j = q - triangle(k) as u64;
        // Letters left in this block: offsets j ..= k.
        let n = rest.len().min((k - j + 1) as usize);
        let (head, tail) = rest.split_at_mut(n);
        // Offsets j .. j + n map to 2k − j down to 2k − j − n + 1.
        fill_runs(seed, 2 * k - j - (n as u64 - 1), head);
        head.reverse();
        (pos, rest) = (pos + n as u64, tail);
    }
}

/// Like [`password`], but maps whole runs of the window at once (see `fill_runs`).
pub fn password_runs(seed: &[u8], begin: u64, length: usize) -> Option<Vec<u8>> {
    let end = begin.checked_add(length as u64)?;
    if seed.is_empty() || (seed.len() == 1 && end > 2) {
        return None;
    }
    let mut letters = vec![0; length];
    fill_runs(seed, begin, &mut letters);
    Some(letters)
}

pub fn part_two_naive(input: &str) -> Option<String> {
    shifted_password(input, OFFSET, password_naive)
}

pub fn part_two(input: &str) -> Option<String> {
    shifted_password(input, OFFSET, password_runs)
}

#[cfg(test)]
mod tests {
    use super::*;

    const EXAMPLE_71: &[u8] =
        b"abcdeacbedccaedebcaecdebcaaccdebcdeaccdebbedeaccdeacbedeaccdceacbedeacc";

    type Extend = fn(&[u8], usize) -> Option<Vec<u8>>;
    const BUILDERS: [(&str, Extend); 3] = [
        ("naive", extend_naive),
        ("prealloc", extend_prealloc),
        ("within", extend_within),
    ];

    use advent_of_code::rng::XorShift;

    /// A random seed of `len` lower-case letters.
    fn random_seed(rng: &mut XorShift, len: usize) -> Vec<u8> {
        (0..len).map(|_| b'a' + (rng.next() % 26) as u8).collect()
    }

    fn input(seed: &str, start: u64, length: usize) -> String {
        format!("Seed: {seed}\nPassword start: {start}\nPassword length: {length}")
    }

    #[test]
    fn test_part_one() {
        let input = advent_of_code::template::read_file("examples", DAY);
        assert_eq!(part_one(&input).as_deref(), Some("dceacbed"));
        assert_eq!(part_one_naive(&input).as_deref(), Some("dceacbed"));
    }

    #[test]
    fn test_extend_steps_from_statement() {
        for (name, extend) in BUILDERS {
            let text = extend(b"abcde", 71).unwrap();
            assert_eq!(&text[..6], b"abcdea", "{name}");
            assert_eq!(&text[..8], b"abcdeacb", "{name}");
            assert_eq!(&text[..11], b"abcdeacbedc", "{name}");
            assert_eq!(text, EXAMPLE_71, "{name}");
        }
    }

    #[test]
    fn test_letter_at_matches_example_string() {
        for (pos, &letter) in EXAMPLE_71.iter().enumerate() {
            assert_eq!(
                letter_at(b"abcde", pos as u64),
                Some(letter),
                "position {pos}"
            );
        }
    }

    #[test]
    fn test_prealloc_is_exact() {
        // `final_len` must equal the naive loop's final length, so the Vec never reallocates.
        for seed_len in 1..=6 {
            let seed = &b"abcdef"[..seed_len];
            for min_len in 0..400 {
                let Some(naive) = extend_naive(seed, min_len) else {
                    continue;
                };
                assert_eq!(final_len(seed_len, min_len), naive.len());
                let within = extend_within(seed, min_len).unwrap();
                assert_eq!(
                    within.capacity(),
                    within.len(),
                    "seed {seed_len}, {min_len}"
                );
            }
        }
    }

    #[test]
    fn test_all_windows_match_naive() {
        // Every start/length window over the example seed and random seeds (incl. length 1).
        let mut rng = XorShift(0x9E37_79B9_7F4A_7C15);
        let mut seeds = vec![b"abcde".to_vec()];
        for len in 1..=8 {
            seeds.push(random_seed(&mut rng, len));
            seeds.push(random_seed(&mut rng, len));
        }
        for seed in &seeds {
            let seed = std::str::from_utf8(seed).unwrap();
            for start in 1..=90 {
                for length in 0..=12 {
                    let input = input(seed, start, length);
                    let expected = part_one_naive(&input);
                    assert_eq!(part_one(&input), expected, "{seed} {start} {length}");
                    for (name, extend) in BUILDERS {
                        let got = part_one_with(&input, extend);
                        assert_eq!(got, expected, "{name}: {seed} {start} {length}");
                    }
                }
            }
        }
    }

    #[test]
    fn test_letter_at_matches_naive_on_long_strings() {
        let mut rng = XorShift(42);
        for len in 2..=10 {
            let seed = random_seed(&mut rng, len);
            let text = extend_within(&seed, 200_000).unwrap();
            for (pos, &letter) in text.iter().enumerate() {
                assert_eq!(letter_at(&seed, pos as u64), Some(letter), "{len} {pos}");
            }
        }
    }

    #[test]
    fn test_edge_cases() {
        // Start 1, window inside the seed, window exactly the seed, empty window.
        assert_eq!(part_one(&input("abcde", 1, 3)).as_deref(), Some("abc"));
        assert_eq!(part_one(&input("abcde", 2, 3)).as_deref(), Some("bcd"));
        assert_eq!(part_one(&input("abcde", 1, 5)).as_deref(), Some("abcde"));
        assert_eq!(part_one(&input("abcde", 1, 6)).as_deref(), Some("abcdea"));
        assert_eq!(part_one(&input("abcde", 7, 0)).as_deref(), Some(""));
        // A one-letter seed can take step 1 only: "x" -> "xx", then step 2 needs 3 letters.
        assert_eq!(part_one(&input("x", 1, 2)).as_deref(), Some("xx"));
        assert_eq!(part_one(&input("x", 2, 1)).as_deref(), Some("x"));
        assert_eq!(part_one(&input("x", 1, 3)), None);
        assert_eq!(part_one_naive(&input("x", 1, 3)), None);
        assert_eq!(part_one(&input("x", 3, 1)), None);
        // A two-letter seed already grows forever.
        assert_eq!(part_one(&input("xy", 1, 8)).as_deref(), Some("xyxxyyxx"));
    }

    #[test]
    fn test_full_steps_near_u64_max() {
        // `full_steps(q)` is the largest k with T(k) <= q; check it right at block boundaries,
        // including the largest blocks that still start below u64::MAX.
        let top = full_steps(u64::MAX);
        assert!(triangle(top) <= u128::from(u64::MAX));
        assert!(triangle(top + 1) > u128::from(u64::MAX));
        for k in (0..50).chain(top - 50..top) {
            let t = triangle(k) as u64;
            let next = triangle(k + 1) as u64;
            assert_eq!(full_steps(t), k);
            assert_eq!(full_steps(next - 1), k);
            assert_eq!(full_steps(next), k + 1);
        }
    }

    #[test]
    fn test_huge_start() {
        // The naive version would need ~10^18 bytes here; the backward mapping needs no memory.
        // Independent oracle: find the step by binary search on exact triangular numbers (not
        // `full_steps`/`isqrt`), hop back until the position is below 200 000 and read the
        // letter from a naively built prefix.
        fn step_by_search(q: u64) -> u64 {
            let (mut lo, mut hi) = (0u64, 1 << 33); // largest k with T(k) <= q lies in [lo, hi)
            while hi - lo > 1 {
                let mid = lo + (hi - lo) / 2;
                if triangle(mid) <= u128::from(q) {
                    lo = mid;
                } else {
                    hi = mid;
                }
            }
            lo
        }
        let seed = b"abcdefgh";
        let s = seed.len() as u64;
        let prefix = extend_naive(seed, 200_000).unwrap();
        for begin in [1_000_000_000_000_000_000, u64::MAX - 16] {
            let letters = password(seed, begin, 16).unwrap();
            for (j, &letter) in letters.iter().enumerate() {
                let mut pos = begin + j as u64;
                while pos >= 200_000 {
                    let k = step_by_search(pos - s);
                    pos = 2 * k - (pos - s - triangle(k) as u64);
                }
                assert_eq!(letter, prefix[pos as usize], "{begin} + {j}");
            }
        }
        // Through `part_one` too (1-based start: the window ends exactly at u64::MAX).
        let last = input("abcdefgh", u64::MAX - 15, 16);
        assert_eq!(part_one(&last).map(|p| p.len()), Some(16));
        let overflow = input("abcdefgh", u64::MAX - 14, 16); // the window would end past u64
        assert_eq!(part_one(&overflow), None);
    }

    #[test]
    fn test_parse_rejects_missing_fields() {
        assert!(parse("Seed: abc\nPassword start: 1").is_none());
        assert!(parse("Seed: abc\nPassword start: 0\nPassword length: 1").is_none());
        assert!(parse("Seed: \nPassword start: 1\nPassword length: 1").is_none());
        assert!(parse("Seed: abc\nPassword start: 1\nPassword length: 1\nx").is_none());
    }

    #[test]
    fn test_parse_skips_blank_lines() {
        // A trailing empty line (or one with only spaces / `\r`) is not a malformed field.
        let example = advent_of_code::template::read_file("examples", DAY);
        let expected = part_one(&example);
        assert!(expected.is_some());
        let padded = format!("\n{}\n\n  \r\n", example.trim_end()).replace('\n', "\r\n");
        assert_eq!(part_one(&padded), expected);
        assert_eq!(part_one_naive(&padded), expected);
        assert_eq!(part_two(&padded), part_two(&example));
        assert_eq!(part_two_naive(&padded), part_two(&example));
    }

    const READERS: [(&str, Password); 3] = [
        ("naive", password_naive),
        ("per letter", password),
        ("runs", password_runs),
    ];

    #[test]
    fn test_part_two() {
        // The statement gives the answer for the example: start 60 + 10^14, 8 letters.
        let input = advent_of_code::template::read_file("examples", DAY);
        assert_eq!(part_two(&input).as_deref(), Some("edebcaac"));
        assert_eq!(part_two_naive(&input).as_deref(), Some("edebcaac"));
        let per_letter = shifted_password(&input, OFFSET, password);
        assert_eq!(per_letter.as_deref(), Some("edebcaac"));
    }

    #[test]
    fn test_offset_zero_is_part_one() {
        let input = advent_of_code::template::read_file("examples", DAY);
        for (name, read) in READERS {
            let got = shifted_password(&input, 0, read);
            assert_eq!(got.as_deref(), Some("dceacbed"), "{name}");
        }
    }

    #[test]
    fn test_readers_match_built_string() {
        // Every reader against a string built naively, for windows that start anywhere (also
        // inside the seed), are long enough to cross several block boundaries and the seed
        // boundary, and include the empty window.
        let mut rng = XorShift(7);
        let mut seeds = vec![b"abcde".to_vec()];
        for len in 2..=9 {
            seeds.push(random_seed(&mut rng, len));
        }
        for seed in &seeds {
            let text = extend_within(seed, 20_000).unwrap();
            for begin in (0..400).chain((19_000..19_700).step_by(7)) {
                for length in [0, 1, 2, 3, 7, 16, 50, 300] {
                    let expected = &text[begin..begin + length];
                    for (name, read) in READERS {
                        let got = read(seed, begin as u64, length).unwrap();
                        assert_eq!(got, expected, "{name}: {seed:?} {begin} {length}");
                    }
                }
            }
        }
    }

    #[test]
    fn test_readers_agree_far_away() {
        // Too far to build the whole string, but the naive reader still builds only ~√pos
        // letters, so all three can be compared, also on windows crossing a block boundary.
        let mut rng = XorShift(11);
        for len in 2..=8 {
            let seed = random_seed(&mut rng, len);
            // T(k) blocks near 10^12: k = 1 414 213 starts a block at s + T(k).
            let boundary = len as u64 + triangle(1_414_213) as u64;
            for begin in [1_000_000_000_000, boundary - 5, OFFSET + 1_238] {
                let expected = password_naive(&seed, begin, 16).unwrap();
                assert_eq!(password(&seed, begin, 16), Some(expected.clone()), "{len}");
                assert_eq!(password_runs(&seed, begin, 16), Some(expected), "{len}");
            }
        }
    }

    #[test]
    fn test_part_two_edge_cases() {
        // A one-letter seed never grows past 2 letters: no password 10^14 letters away.
        for (name, read) in READERS {
            assert_eq!(
                shifted_password(&input("x", 1, 1), OFFSET, read),
                None,
                "{name}"
            );
            assert_eq!(read(b"x", 0, 2), Some(b"xx".to_vec()), "{name}");
            assert_eq!(read(b"x", 0, 3), None, "{name}");
        }
        // A start near u64::MAX: adding the offset overflows → None, not a panic.
        let huge = input("abcdefgh", u64::MAX - 20, 4);
        assert_eq!(part_two(&huge), None);
        assert_eq!(part_two_naive(&huge), None);
        // An empty window.
        assert_eq!(part_two(&input("abcde", 60, 0)).as_deref(), Some(""));
        assert_eq!(part_two_naive(&input("abcde", 60, 0)).as_deref(), Some(""));
    }
}
