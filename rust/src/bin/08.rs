//! Day 8: Word Pass. Algorithm and measurements: `docs/day08.md`.
//!
//! Both parts use the shared reference algorithm (`../docs/algorithms.md`): each letter of the
//! password is mapped back into the seed, finding its block by an integer binary search. The
//! contract follows the Rattle port (field rules, length and position limits).

advent_of_code::solution!(8);

/// Part two adds this to the 1-based password start.
pub const OFFSET: u64 = 100_000_000_000_000;

/// Positions beyond this are unsupported, so that the string length after `n` steps
/// (`seed + n (n + 1) / 2`, with `n <= 2^31`) never overflows a `u64`.
const MAX_POSITION: u64 = 1 << 60;

/// The password is held in memory, so its length is capped (longer is unsupported).
const MAX_LENGTH: u64 = 1 << 20;

/// Seed and password window (`start` is 1-based, as in the puzzle).
pub struct Params<'a> {
    pub seed: &'a [u8],
    pub start: u64,
    pub length: u64,
}

/// The three `key: value` lines in any order; blank lines are skipped. `None` for any other
/// line, a field given twice, a missing field, a seed that is not lower-case letters, an
/// unreadable number or start 0.
pub fn parse(input: &str) -> Option<Params<'_>> {
    let (mut seed, mut start, mut length) = (None, None, None);
    for line in input.lines() {
        let line = line.trim();
        if line.is_empty() {
            continue;
        }
        let (key, value) = line.split_once(':')?;
        let value = value.trim();
        let slot_was_empty = match key.trim() {
            "Seed" => seed.replace(value.as_bytes()).is_none(),
            "Password start" => start.replace(value.parse::<u64>().ok()?).is_none(),
            "Password length" => length.replace(value.parse::<u64>().ok()?).is_none(),
            _ => return None,
        };
        if !slot_was_empty {
            return None; // a field given twice
        }
    }
    let seed: &[u8] = seed?;
    if seed.is_empty() || !seed.iter().all(u8::is_ascii_lowercase) {
        return None;
    }
    Some(Params {
        seed,
        start: start.filter(|&s| s >= 1)?,
        length: length?,
    })
}

/// The string length after `n` steps: the seed plus `1 + 2 + … + n` letters.
fn length_after(seed_len: u64, n: u64) -> u64 {
    seed_len + n * (n + 1) / 2
}

/// The letter at 1-based position `p` of the grown string.
///
/// Step `n` appends, reversed, the `n` letters starting at letter `n`: the `k`-th letter of its
/// block (from 1) is a copy of position `2n - k`, which is far smaller (about `2 √(2p)`). The
/// block that holds `p` is found by a binary search for the smallest `n` with
/// `length_after(n) >= p`; repeat until the position falls into the seed.
///
/// The caller checks `1 <= p <= MAX_POSITION` and that the string grows that far.
fn letter_at(seed: &[u8], p: u64) -> u8 {
    let seed_len = seed.len() as u64;
    let mut at = p;
    while at > seed_len {
        let (mut lo, mut hi) = (1u64, 1u64 << 31);
        while lo < hi {
            let mid = lo + (hi - lo) / 2;
            if length_after(seed_len, mid) >= at {
                hi = mid;
            } else {
                lo = mid + 1;
            }
        }
        let k = at - length_after(seed_len, lo - 1);
        at = 2 * lo - k;
    }
    seed[(at - 1) as usize]
}

/// Checks the window `first .. first + length` (1-based) against the limits: `None` if it is too
/// long, reaches beyond `MAX_POSITION`, or reaches beyond the two letters that a one-letter seed
/// grows to (its step 2 would read a third letter that does not exist).
fn window(seed: &[u8], first: u64, length: u64) -> Option<()> {
    let last = first.checked_add(length)?.checked_sub(1)?;
    if length > MAX_LENGTH || (length > 0 && last > MAX_POSITION) {
        return None;
    }
    if seed.len() == 1 && length > 0 && last > 2 {
        return None;
    }
    Some(())
}

/// The password `offset` letters after the given start, letter by letter.
fn password(input: &str, offset: u64) -> Option<String> {
    let params = parse(input)?;
    let first = params.start.checked_add(offset)?;
    window(params.seed, first, params.length)?;
    let letters = (first..first + params.length).map(|p| letter_at(params.seed, p) as char);
    Some(letters.collect())
}

pub fn part_one(input: &str) -> Option<String> {
    password(input, 0)
}

pub fn part_two(input: &str) -> Option<String> {
    password(input, OFFSET)
}

// --- Naive twins (test oracles) ----------------------------------------------------------------

/// Builds the string until it has at least `min_len` letters: step `n` (1-based) appends the `n`
/// letters starting at the `n`-th letter, reversed, one `push` at a time. `None` if a step needs
/// letters that do not exist (only for a one-letter seed).
fn extend_naive(seed: &[u8], min_len: usize) -> Option<Vec<u8>> {
    let mut text = seed.to_vec();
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

/// The first, straightforward solution of part one: build the string up to the window's end.
pub fn part_one_naive(input: &str) -> Option<String> {
    let params = parse(input)?;
    window(params.seed, params.start, params.length)?;
    if params.length == 0 {
        return Some(String::new()); // even where a one-letter seed never grows to
    }
    let begin = usize::try_from(params.start - 1).ok()?;
    let end = begin.checked_add(usize::try_from(params.length).ok()?)?;
    let text = extend_naive(params.seed, end)?;
    String::from_utf8(text[begin..end].to_vec()).ok()
}

/// The straightforward version of part two. Building the string up to position 10^14 would need
/// 100 TB, so it jumps back once: a letter in block `n` is a copy of the letter at `2n - k` (see
/// [`letter_at`]), which is below `2 √(2p)`, about 2.8 · 10^7 here. The block is found by walking
/// the steps one by one (no binary search), and the letters are then read from a string built
/// naively up to the largest target (about 28 MB). Time and memory O(√start + length).
pub fn part_two_naive(input: &str) -> Option<String> {
    let params = parse(input)?;
    let seed_len = params.seed.len() as u64;
    let first = params.start.checked_add(OFFSET)?;
    window(params.seed, first, params.length)?;
    // Walk to the block that holds `first`: step `n` appends positions
    // `block_start + 1 ..= block_start + n` (1-based).
    let (mut n, mut block_start) = (1u64, seed_len);
    let mut targets = Vec::new();
    for p in first..first + params.length {
        if p <= seed_len {
            targets.push(p);
            continue;
        }
        while p > block_start + n {
            block_start += n;
            n += 1;
        }
        targets.push(2 * n - (p - block_start));
    }
    let max = targets.iter().copied().max().unwrap_or(0);
    let text = extend_naive(params.seed, usize::try_from(max).ok()?)?;
    let letters = targets.iter().map(|&t| text[t as usize - 1] as char);
    Some(letters.collect())
}

#[cfg(test)]
mod tests {
    use super::*;
    use advent_of_code::rng::XorShift;

    const EXAMPLE_71: &[u8] =
        b"abcdeacbedccaedebcaecdebcaaccdebcdeaccdebbedeaccdeacbedeaccdceacbedeacc";

    /// A random seed of `len` lower-case letters.
    fn random_seed(rng: &mut XorShift, len: usize) -> String {
        (0..len)
            .map(|_| (b'a' + rng.below(26) as u8) as char)
            .collect()
    }

    fn input(seed: &str, start: u64, length: u64) -> String {
        format!("Seed: {seed}\nPassword start: {start}\nPassword length: {length}")
    }

    #[test]
    fn test_part_one() {
        let input = advent_of_code::template::read_file("examples", DAY);
        assert_eq!(part_one(&input).as_deref(), Some("dceacbed"));
        assert_eq!(part_one_naive(&input).as_deref(), Some("dceacbed"));
    }

    #[test]
    fn test_part_two() {
        // The statement gives the answer for the example: start 60 + 10^14, 8 letters.
        let input = advent_of_code::template::read_file("examples", DAY);
        assert_eq!(part_two(&input).as_deref(), Some("edebcaac"));
        assert_eq!(part_two_naive(&input).as_deref(), Some("edebcaac"));
    }

    #[test]
    fn test_steps_from_statement() {
        assert_eq!(extend_naive(b"abcde", 71).unwrap(), EXAMPLE_71);
        for (i, &letter) in EXAMPLE_71.iter().enumerate() {
            assert_eq!(
                letter_at(b"abcde", i as u64 + 1),
                letter,
                "position {}",
                i + 1
            );
        }
    }

    #[test]
    fn test_letter_at_matches_built_strings() {
        let mut rng = XorShift(42);
        for len in 2..=10 {
            let seed = random_seed(&mut rng, len);
            let text = extend_naive(seed.as_bytes(), 200_000).unwrap();
            for (i, &letter) in text.iter().enumerate() {
                assert_eq!(
                    letter_at(seed.as_bytes(), i as u64 + 1),
                    letter,
                    "{seed} {i}"
                );
            }
        }
    }

    #[test]
    fn test_all_windows_match_naive() {
        // Every start/length window over the example seed and random seeds (incl. length 1).
        let mut rng = XorShift(0x9E37_79B9_7F4A_7C15);
        let mut seeds = vec!["abcde".to_string()];
        for len in 1..=8 {
            seeds.push(random_seed(&mut rng, len));
            seeds.push(random_seed(&mut rng, len));
        }
        for seed in &seeds {
            for start in 1..=90 {
                for length in 0..=12 {
                    let input = input(seed, start, length);
                    assert_eq!(
                        part_one(&input),
                        part_one_naive(&input),
                        "{seed} {start} {length}"
                    );
                }
            }
        }
    }

    #[test]
    fn test_part_two_matches_naive_on_random_seeds() {
        let mut rng = XorShift(11);
        for len in 2..=8 {
            let seed = random_seed(&mut rng, len);
            for start in [1, 1_238, 7_777_777] {
                let input = input(&seed, start, 16);
                assert_eq!(part_two(&input), part_two_naive(&input), "{seed} {start}");
            }
        }
    }

    #[test]
    fn test_edge_cases() {
        assert_eq!(part_one(&input("abcde", 1, 3)).as_deref(), Some("abc"));
        assert_eq!(part_one(&input("abcde", 1, 6)).as_deref(), Some("abcdea"));
        assert_eq!(part_one(&input("abcde", 7, 0)).as_deref(), Some(""));
        // A one-letter seed can take step 1 only: "x" -> "xx", then step 2 needs 3 letters.
        assert_eq!(part_one(&input("x", 1, 2)).as_deref(), Some("xx"));
        assert_eq!(part_one(&input("x", 2, 1)).as_deref(), Some("x"));
        for solve in [part_one, part_one_naive] {
            assert_eq!(solve(&input("x", 1, 3)), None);
            assert_eq!(solve(&input("x", 3, 1)), None);
        }
        assert_eq!(part_two(&input("x", 1, 1)), None);
        assert_eq!(part_one(&input("xy", 1, 8)).as_deref(), Some("xyxxyyxx"));
    }

    #[test]
    fn test_limits() {
        // Position 2^60 itself is the last one allowed.
        assert_eq!(part_one(&input("ab", 1 << 60, 1)).map(|p| p.len()), Some(1));
        assert_eq!(part_one(&input("ab", 1 << 60, 2)), None);
        assert_eq!(
            part_one(&input("ab", 1, MAX_LENGTH)).map(|p| p.len()),
            Some(1 << 20)
        );
        assert_eq!(part_one(&input("ab", 1, MAX_LENGTH + 1)), None);
        // A start near u64::MAX: adding the offset overflows → None, not a panic.
        assert_eq!(part_two(&input("abcdefgh", u64::MAX - 20, 4)), None);
        assert_eq!(part_two_naive(&input("abcdefgh", u64::MAX - 20, 4)), None);
    }

    #[test]
    fn test_parse() {
        assert!(parse("Seed: abc\nPassword start: 1").is_none());
        assert!(parse("Seed: abc\nPassword start: 0\nPassword length: 1").is_none());
        assert!(parse("Seed: \nPassword start: 1\nPassword length: 1").is_none());
        assert!(parse("Seed: Abc\nPassword start: 1\nPassword length: 1").is_none());
        assert!(parse("Seed: abc\nPassword start: 1\nPassword length: 1\nx").is_none());
        assert!(parse("Seed: ab\nSeed: ab\nPassword start: 1\nPassword length: 1").is_none());
        // Blank lines, CRLF and fields in any order are fine.
        let padded = "\r\nPassword length: 8\r\n  \r\nSeed: abcde\r\nPassword start: 60\r\n\r\n";
        assert_eq!(part_one(padded).as_deref(), Some("dceacbed"));
        assert_eq!(part_two(padded).as_deref(), Some("edebcaac"));
    }
}
