//! Tiny deterministic xorshift64 generator for the randomised tests (the project has no `rand`
//! dependency): reproducible "random" inputs from a fixed seed. Used by days 1, 2 and 4–11.

/// xorshift64 (Marsaglia). The seed must not be 0, or every number is 0.
pub struct XorShift(pub u64);

impl XorShift {
    /// The next number: one xorshift64 step.
    #[allow(clippy::should_implement_trait)] // not an `Iterator`: it never ends
    pub fn next(&mut self) -> u64 {
        self.0 ^= self.0 << 13;
        self.0 ^= self.0 >> 7;
        self.0 ^= self.0 << 17;
        self.0
    }

    /// A number in `0..n` (`n > 0`; the slight modulo bias does not matter for tests).
    pub fn below(&mut self, n: usize) -> usize {
        (self.next() % n as u64) as usize
    }

    /// Fisher–Yates shuffle.
    pub fn shuffle<T>(&mut self, items: &mut [T]) {
        for i in (1..items.len()).rev() {
            items.swap(i, self.below(i + 1));
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_known_sequence() {
        // The first xorshift64 (13, 7, 17) outputs for seed 1.
        let mut rng = XorShift(1);
        assert_eq!(rng.next(), 1_082_269_761);
        assert_eq!(rng.next(), 1_152_992_998_833_853_505);
    }

    #[test]
    fn test_below_and_shuffle() {
        let mut rng = XorShift(42);
        assert!((0..1000).all(|_| rng.below(7) < 7));
        let mut items: Vec<u32> = (0..50).collect();
        rng.shuffle(&mut items);
        assert_ne!(items, (0..50).collect::<Vec<_>>());
        items.sort_unstable();
        assert_eq!(items, (0..50).collect::<Vec<_>>());
    }
}
