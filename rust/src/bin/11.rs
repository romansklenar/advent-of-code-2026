//! Day 11: Sprawling Warehouse. Algorithm and measurements: `docs/day11.md`.
//!
//! Part two uses the shared reference algorithm (`../docs/algorithms.md`): forward boundary
//! deltas, as in the Go port. All arithmetic is checked `i64`; an overflow gives `None`.
advent_of_code::solution!(11);

/// The number the program starts from (part one) and must produce (part two).
const ITEM: i64 = 2026;

/// The optional condition of an instruction.
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Guard {
    Always,
    /// `if acc < y`
    Below(i64),
    /// `if acc > y`
    Above(i64),
}

impl Guard {
    fn holds(self, acc: i64) -> bool {
        match self {
            Guard::Always => true,
            Guard::Below(y) => acc < y,
            Guard::Above(y) => acc > y,
        }
    }
}

/// One instruction: `acc = acc + x` (`negate` false) or `acc = x - acc` (`negate` true),
/// run only when its guard holds.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Instruction {
    pub negate: bool,
    pub x: i64,
    pub guard: Guard,
}

impl Instruction {
    /// The operation (ignoring the guard); `None` on overflow.
    fn apply(&self, acc: i64) -> Option<i64> {
        if self.negate {
            self.x.checked_sub(acc)
        } else {
            acc.checked_add(self.x)
        }
    }
}

/// A number, refusing the two values at each end of the `i64` range so that a guard's `y + 1`
/// and the sum of the `|x|` (see [`bound`]) can be computed without special cases.
fn number(text: &str) -> Option<i64> {
    let n: i64 = text.parse().ok()?;
    (n > i64::MIN + 1 && n < i64::MAX - 1).then_some(n)
}

/// One instruction per line: `acc = acc + X` or `acc = X - acc`, optionally followed by
/// `if acc < Y` or `if acc > Y`, words separated by whitespace. Blank lines are skipped; an
/// empty program is the identity. Anything else is malformed (`None`).
pub fn parse(input: &str) -> Option<Vec<Instruction>> {
    let mut program = Vec::new();
    for line in input.lines() {
        let words: Vec<&str> = line.split_whitespace().collect();
        let (negate, x, rest) = match words.as_slice() {
            [] => continue,
            ["acc", "=", "acc", "+", x, rest @ ..] => (false, number(x)?, rest),
            ["acc", "=", x, "-", "acc", rest @ ..] => (true, number(x)?, rest),
            _ => return None,
        };
        let guard = match rest {
            [] => Guard::Always,
            ["if", "acc", "<", y] => Guard::Below(number(y)?),
            ["if", "acc", ">", y] => Guard::Above(number(y)?),
            _ => return None,
        };
        program.push(Instruction { negate, x, guard });
    }
    Some(program)
}

/// Runs the program on `acc`; `None` if a value leaves the `i64` range.
pub fn run(program: &[Instruction], mut acc: i64) -> Option<i64> {
    for ins in program {
        if ins.guard.holds(acc) {
            acc = ins.apply(acc)?;
        }
    }
    Some(acc)
}

pub fn part_one(input: &str) -> Option<i64> {
    run(&parse(input)?, ITEM)
}

/// Every instruction changes `|acc|` by at most `|x|`, so `|f(v)| >= |v| - sum |x|`: only inputs
/// with `|v| <= |target| + sum |x|` can reach `target`.
fn bound(program: &[Instruction], target: i64) -> Option<i64> {
    program
        .iter()
        .try_fold(target.abs(), |b, ins| b.checked_add(ins.x.abs()))
}

/// From accumulator value `at` upwards, `count` more inputs reach each value (`count < 0`:
/// fewer). The number of inputs reaching `v` is the sum of the counts of all deltas at `<= v`.
#[derive(Clone, Copy, Debug)]
struct Delta {
    at: i64,
    count: i64,
}

impl Delta {
    /// Applies the operation of `ins`: a shift moves the step by `x`; the mirror image
    /// `acc -> x - acc` turns a step between `at - 1` and `at` into the opposite step between
    /// `x - at` and `x - at + 1`.
    fn moved(self, ins: &Instruction) -> Option<Delta> {
        if ins.negate {
            let at = ins.x.checked_sub(self.at)?.checked_add(1)?;
            Some(Delta {
                at,
                count: -self.count,
            })
        } else {
            let at = self.at.checked_add(ins.x)?;
            Some(Delta { at, ..self })
        }
    }
}

/// Counts the integers the program maps to `target`, following how many inputs reach each value
/// as an unsorted list of [`Delta`]s. It starts with every input in `-bound..=bound` reached once.
/// An instruction moves the deltas on the side of its guard where it runs and leaves the others;
/// a guard also cuts the count at its boundary, which adds one delta on each side (so the list
/// grows by at most two per guard and is never sorted or merged).
fn count_preimages(program: &[Instruction], target: i64) -> Option<i64> {
    let b = bound(program, target)?;
    let mut deltas = vec![
        Delta { at: -b, count: 1 },
        Delta {
            at: b.checked_add(1)?,
            count: -1,
        },
    ];
    for ins in program {
        // `cut` is the first value above the guard's boundary; `below` counts the inputs that
        // reach `cut - 1`, the count the boundary cuts off.
        let cut = match ins.guard {
            Guard::Always => i64::MIN,
            Guard::Below(y) => y,
            Guard::Above(y) => y + 1, // `number` keeps `y + 1` in range
        };
        let mut below = 0i64;
        for delta in &mut deltas {
            if delta.at < cut {
                below = below.checked_add(delta.count)?;
            }
            if ins.guard.holds(delta.at) {
                *delta = delta.moved(ins)?;
            }
        }
        if ins.guard == Guard::Always || below == 0 {
            continue;
        }
        // The count drops by `below` at `cut` on the lower side and rises by `below` at `cut` on
        // the upper side; the delta on the side where the instruction runs moves with it.
        let mut lower = Delta {
            at: cut,
            count: -below,
        };
        let mut upper = Delta {
            at: cut,
            count: below,
        };
        match ins.guard {
            Guard::Below(_) => lower = lower.moved(ins)?,
            _ => upper = upper.moved(ins)?,
        }
        deltas.push(lower);
        deltas.push(upper);
    }
    deltas
        .iter()
        .filter(|delta| delta.at <= target)
        .try_fold(0i64, |sum, delta| sum.checked_add(delta.count))
}

pub fn part_two(input: &str) -> Option<i64> {
    count_preimages(&parse(input)?, ITEM)
}

/// An inclusive interval of accumulator values.
type Interval = (i64, i64);

/// Splits `lo..=hi` by a guard into the part where the instruction runs and the part where it
/// is skipped; each part is one interval or empty.
fn split(guard: Guard, (lo, hi): Interval) -> (Option<Interval>, Option<Interval>) {
    let interval = |a: i64, b: i64| (a <= b).then_some((a, b));
    match guard {
        Guard::Always => (interval(lo, hi), None),
        Guard::Below(y) => (interval(lo, hi.min(y - 1)), interval(lo.max(y), hi)),
        Guard::Above(y) => (interval(lo.max(y + 1), hi), interval(lo, hi.min(y))),
    }
}

/// The accumulator values before `ins` that end up in `after`, sorted and merged: the values the
/// operation maps into an interval where the guard holds, plus the interval itself where it
/// does not. `acc + x` is undone by subtracting `x`; `x - acc` is its own inverse.
fn preimage(ins: &Instruction, after: &[Interval]) -> Option<Vec<Interval>> {
    let mut before = Vec::with_capacity(after.len() * 2);
    for &(lo, hi) in after {
        let undone = if ins.negate {
            (ins.x.checked_sub(hi)?, ins.x.checked_sub(lo)?)
        } else {
            (lo.checked_sub(ins.x)?, hi.checked_sub(ins.x)?)
        };
        before.extend(split(ins.guard, undone).0);
        before.extend(split(ins.guard, (lo, hi)).1);
    }
    before.sort_unstable();
    let mut merged: Vec<Interval> = Vec::with_capacity(before.len());
    for (lo, hi) in before {
        match merged.last_mut() {
            Some(last) if lo <= last.1.saturating_add(1) => last.1 = last.1.max(hi),
            _ => merged.push((lo, hi)),
        }
    }
    Some(merged)
}

/// The first straightforward version, kept as the test oracle: walk the program backwards from
/// `{2026}`, keeping the set of inputs that reach it as sorted, merged intervals.
pub fn part_two_naive(input: &str) -> Option<i64> {
    let program = parse(input)?;
    let mut ranges = vec![(ITEM, ITEM)];
    for ins in program.iter().rev() {
        ranges = preimage(ins, &ranges)?;
    }
    ranges.iter().try_fold(0i64, |sum, &(lo, hi)| {
        sum.checked_add(hi.checked_sub(lo)?.checked_add(1)?)
    })
}

/// The fastest Rust version ("best per language" benchmark), restored from commit `90e72ff`;
/// see `docs/day11.md`.
pub mod best {
    /// The optional condition of an instruction.
    #[derive(Clone, Copy, Debug, PartialEq)]
    pub enum Guard {
        Always,
        /// `if acc < y`
        Below(i128),
        /// `if acc > y`
        Above(i128),
    }

    impl Guard {
        fn holds(self, acc: i128) -> bool {
            match self {
                Guard::Always => true,
                Guard::Below(y) => acc < y,
                Guard::Above(y) => acc > y,
            }
        }
    }

    /// One instruction: `acc = acc + x` (`negate` false) or `acc = x - acc` (`negate` true),
    /// run only when its guard holds.
    #[derive(Clone, Copy, Debug, PartialEq)]
    pub struct Instruction {
        pub negate: bool,
        pub x: i128,
        pub guard: Guard,
    }

    impl Instruction {
        fn apply(&self, acc: i128) -> i128 {
            if self.negate {
                self.x - acc
            } else {
                acc + self.x
            }
        }
    }

    /// A decimal number with an optional `-`; unlike `str::parse` it rejects a leading `+`.
    /// It must fit an `i64`, so that the `i128` accumulator cannot overflow on any program
    /// shorter than 2^63 instructions.
    fn number(text: &str) -> i128 {
        let digits = text.strip_prefix('-').unwrap_or(text);
        assert!(
            !digits.is_empty() && digits.bytes().all(|b| b.is_ascii_digit()),
            "expected a number, found {text:?}"
        );
        i128::from(text.parse::<i64>().expect("a number in the i64 range"))
    }

    pub fn parse(input: &str) -> Vec<Instruction> {
        input
            .lines()
            .map(str::trim)
            .filter(|l| !l.is_empty())
            .map(|line| {
                let rest = line.strip_prefix("acc = ").expect("acc = ...");
                let (expr, guard) = match rest.split_once(" if acc ") {
                    Some((e, g)) => {
                        let (op, y) = g.split_once(' ').expect("guard");
                        let y = number(y);
                        let guard = match op {
                            "<" => Guard::Below(y),
                            ">" => Guard::Above(y),
                            _ => panic!("unknown guard operator {op:?}"),
                        };
                        (e, guard)
                    }
                    None => (rest, Guard::Always),
                };
                let (negate, x) = if let Some(x) = expr.strip_prefix("acc + ") {
                    (false, number(x))
                } else {
                    let x = expr.strip_suffix(" - acc").expect("x - acc");
                    (true, number(x))
                };
                Instruction { negate, x, guard }
            })
            .collect()
    }

    pub fn run(program: &[Instruction], mut acc: i128) -> i128 {
        for ins in program {
            if ins.guard.holds(acc) {
                acc = ins.apply(acc);
            }
        }
        acc
    }

    pub fn part_one_best(input: &str) -> Option<i128> {
        Some(run(&parse(input), 2026))
    }

    /// best = reference: the forward boundary deltas beat the earlier backward interval walk
    /// (`docs/day11.md`).
    pub fn part_two_best(input: &str) -> Option<i64> {
        super::part_two(input)
    }

    #[cfg(test)]
    mod tests {
        use super::*;
        use advent_of_code::rng::XorShift;
        use advent_of_code::template::read_file;

        /// A random program of 1–12 instructions with small constants, as text.
        fn random_program(rng: &mut XorShift) -> String {
            let mut text = String::new();
            for _ in 0..1 + rng.below(12) {
                let x = rng.below(101) as i64 - 50;
                if rng.below(2) == 0 {
                    text += &format!("acc = acc + {x}");
                } else {
                    text += &format!("acc = {x} - acc");
                }
                match rng.below(3) {
                    0 => text += &format!(" if acc < {}", rng.below(121) as i64 - 60),
                    1 => text += &format!(" if acc > {}", rng.below(121) as i64 - 60),
                    _ => {}
                }
                text.push('\n');
            }
            text
        }

        /// Programs both parsers accept: the best variant must match the reference, also when
        /// run from other start values.
        #[test]
        fn test_best_matches_reference_on_random_programs() {
            let mut rng = XorShift(0x1111_2026_0000_0001);
            for _ in 0..1000 {
                let text = random_program(&mut rng);
                let expected = super::super::part_one(&text).map(i128::from);
                assert_eq!(part_one_best(&text), expected, "{text}");
                let (program, reference) = (parse(&text), super::super::parse(&text).unwrap());
                for x in -100..=100 {
                    let expected = super::super::run(&reference, x).map(i128::from);
                    assert_eq!(
                        Some(run(&program, i128::from(x))),
                        expected,
                        "{text} x = {x}"
                    );
                }
            }
        }

        #[test]
        #[should_panic(expected = "unknown guard operator")]
        fn test_parser_rejects_unknown_operator() {
            parse("acc = acc + 1 if acc == 5\n");
        }

        #[test]
        #[should_panic(expected = "expected a number")]
        fn test_parser_rejects_plus_sign() {
            parse("acc = acc + +5\n");
        }

        #[test]
        #[should_panic(expected = "x - acc")]
        fn test_parser_checks_fixed_parts() {
            // `acc - 5` is not in the grammar; it must not be read as `acc + 5`.
            parse("acc = acc - 5\n");
        }

        #[test]
        #[should_panic(expected = "x - acc")]
        fn test_parser_checks_the_mirror_form() {
            // `5 + acc` must not be read as `5 - acc`.
            parse("acc = 5 + acc\n");
        }

        #[test]
        #[should_panic(expected = "unknown guard operator")]
        fn test_strict_parser_rejects_unknown_operator() {
            parse("acc = acc + 1 if acc <= 5\n");
        }

        #[test]
        fn test_part_one() {
            assert_eq!(
                part_one_best(&read_file("examples", super::super::DAY)),
                Some(3545)
            );
            // The worked example from the statement: 11 -> 8 -> 85, and the guard demo.
            let prog = parse("acc = acc + -3\nacc = 93 - acc\n");
            assert_eq!(run(&prog, 11), 85);
            let guard = parse("acc = acc + 10 if acc < 100\nacc = acc + 10 if acc < 100\n");
            assert_eq!(run(&guard, 90), 100);
        }

        #[test]
        fn test_part_two_delegates() {
            let input = read_file("examples", super::super::DAY);
            assert_eq!(part_two_best(&input), Some(40));
        }

        #[test]
        #[should_panic(expected = "a number in the i64 range")]
        fn test_parser_rejects_numbers_beyond_i64() {
            parse("acc = acc + 9223372036854775808\n");
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use advent_of_code::rng::XorShift;
    use advent_of_code::template::read_file;

    /// A random program of 0–12 instructions with small constants, as text.
    fn random_program(rng: &mut XorShift) -> String {
        let mut text = String::new();
        for _ in 0..rng.below(13) {
            let x = rng.below(101) as i64 - 50;
            if rng.below(2) == 0 {
                text += &format!("acc = acc + {x}");
            } else {
                text += &format!("acc = {x} - acc");
            }
            match rng.below(3) {
                0 => text += &format!(" if acc < {}", rng.below(121) as i64 - 60),
                1 => text += &format!(" if acc > {}", rng.below(121) as i64 - 60),
                _ => {}
            }
            text.push('\n');
        }
        text
    }

    #[test]
    fn test_part_one() {
        assert_eq!(part_one(&read_file("examples", DAY)), Some(3545));
        // The worked example from the statement: 11 -> 8 -> 85, and the guard demo.
        let prog = parse("acc = acc + -3\nacc = 93 - acc\n").unwrap();
        assert_eq!(run(&prog, 11), Some(85));
        let guard = parse("acc = acc + 10 if acc < 100\nacc = acc + 10 if acc < 100\n").unwrap();
        assert_eq!(run(&guard, 90), Some(100));
    }

    #[test]
    fn test_part_two() {
        let input = read_file("examples", DAY);
        assert_eq!(part_two(&input), Some(40));
        assert_eq!(part_two_naive(&input), Some(40));
        // Brute force over a window that contains every solution of the example.
        let program = parse(&input).unwrap();
        let brute: Vec<i64> = (-20_000..20_000)
            .filter(|&x| run(&program, x) == Some(ITEM))
            .collect();
        assert_eq!(brute.len(), 40);
        assert_eq!((brute[0], brute[39]), (412, 507));
    }

    #[test]
    fn test_part_two_small_programs() {
        for solve in [part_two, part_two_naive] {
            // A program without instructions maps only 2026 to 2026.
            assert_eq!(solve(""), Some(1));
            // One guarded instruction: 2026 can come from the skipped side (2026 itself) and
            // from the side where it runs; each only when the preimage lies on that side.
            assert_eq!(solve("acc = 4052 - acc if acc > 3000\n"), Some(1));
            assert_eq!(solve("acc = 4052 - acc if acc < 3000\n"), Some(1));
            assert_eq!(solve("acc = acc + 0 if acc < 3000\n"), Some(1));
            assert_eq!(solve("acc = 5000 - acc if acc > 2500\n"), Some(2));
        }
    }

    #[test]
    fn test_reference_matches_naive_and_brute_force() {
        let mut rng = XorShift(0x1111_2026_0000_0002);
        let mut nonzero = 0;
        for _ in 0..1000 {
            let text = random_program(&mut rng);
            let program = parse(&text).unwrap();
            let target = rng.below(81) as i64 - 40;
            let reference = count_preimages(&program, target).unwrap();
            // Brute force over the window that contains every preimage.
            let b = bound(&program, target).unwrap();
            let brute = (-b..=b)
                .filter(|&x| run(&program, x) == Some(target))
                .count();
            assert_eq!(reference, brute as i64, "{text} target {target}");
            assert!(reference <= 1 << program.len(), "{text}");
            nonzero += usize::from(reference > 0);
        }
        assert!(nonzero > 100, "too few cases with solutions: {nonzero}");
        for _ in 0..300 {
            let text = random_program(&mut rng);
            assert_eq!(part_two(&text), part_two_naive(&text), "{text}");
        }
    }

    #[test]
    fn test_malformed_input() {
        for bad in [
            "acc = acc + 1 if acc == 5\n",
            "acc = acc + 1 if acc <= 5\n",
            "acc = acc - 5\n", // not `acc + 5`
            "acc = 5 + acc\n", // not `5 - acc`
            "acc = acc + x\n",
            "acc = acc + 1 if acc <\n",
            "acc = acc + 9223372036854775807\n", // too close to the end of the range
        ] {
            assert_eq!(parse(bad), None, "{bad}");
            assert_eq!(part_one(bad), None, "{bad}");
            assert_eq!(part_two(bad), None, "{bad}");
        }
        // Whitespace is free.
        assert_eq!(part_one("  acc   =  acc +  4 \r\n\n"), Some(2030));
    }

    #[test]
    fn test_overflow_is_none() {
        let big = "acc = acc + 9223372036854775000\nacc = acc + 9223372036854775000\n";
        assert_eq!(part_one(big), None);
        assert_eq!(part_two(big), None);
    }
}
