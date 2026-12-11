advent_of_code::solution!(11);

/// One instruction: `acc = acc + x` (`negate` false) or `acc = x - acc` (`negate` true),
/// optionally guarded by `acc < y` or `acc > y`.
#[derive(Clone, Copy, Debug)]
pub struct Instruction {
    pub negate: bool,
    pub x: i128,
    pub guard: Option<(bool, i128)>, // (is_less_than, y)
}

pub fn parse(input: &str) -> Vec<Instruction> {
    input
        .lines()
        .filter(|l| !l.trim().is_empty())
        .map(|line| {
            let rest = line.trim().strip_prefix("acc = ").expect("acc = ...");
            let (expr, guard) = match rest.split_once(" if acc ") {
                Some((e, g)) => {
                    let (op, y) = g.split_once(' ').expect("guard");
                    (e, Some((op == "<", y.parse().expect("guard value"))))
                }
                None => (rest, None),
            };
            let (negate, x) = if let Some(x) = expr.strip_prefix("acc + ") {
                (false, x.parse().expect("x"))
            } else {
                let x = expr.strip_suffix(" - acc").expect("x - acc");
                (true, x.parse().expect("x"))
            };
            Instruction { negate, x, guard }
        })
        .collect()
}

pub fn run(program: &[Instruction], mut acc: i128) -> i128 {
    for ins in program {
        let active = match ins.guard {
            None => true,
            Some((true, y)) => acc < y,
            Some((false, y)) => acc > y,
        };
        if active {
            acc = if ins.negate { ins.x - acc } else { acc + ins.x };
        }
    }
    acc
}

pub fn part_one(input: &str) -> Option<i128> {
    Some(run(&parse(input), 2026))
}

pub fn part_two(input: &str) -> Option<u64> {
    let _ = input;
    None
}

#[cfg(test)]
mod tests {
    use super::*;
    use advent_of_code::template::read_file;

    #[test]
    fn test_part_one() {
        assert_eq!(part_one(&read_file("examples", DAY)), Some(3545));
        // The worked example from the statement: 11 -> 8 -> 85, and the guard demo.
        let prog = parse("acc = acc + -3\nacc = 93 - acc\n");
        assert_eq!(run(&prog, 11), 85);
        let guard = parse("acc = acc + 10 if acc < 100\nacc = acc + 10 if acc < 100\n");
        assert_eq!(run(&guard, 90), 100);
    }

    #[test]
    fn test_part_two() {
        assert_eq!(part_two(&read_file("examples", DAY)), None);
    }
}
