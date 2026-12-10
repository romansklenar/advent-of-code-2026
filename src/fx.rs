//! A small, fast, non-cryptographic hasher for `HashMap` / `HashSet` (the idea of rustc's
//! `FxHasher`): per 8 bytes one rotate, xor and multiply. The default `SipHash` resists
//! hash-flooding attacks, which our own puzzle inputs don't need. Used by days 5, 7 and 10, and by
//! the fallbacks for large IDs of days 1 and 6.

use std::collections::{HashMap, HashSet};
use std::hash::{BuildHasherDefault, Hasher};

const K: u64 = 0xf135_7aea_2e62_a9c5;

#[derive(Default, Clone, Copy)]
pub struct FxHasher(u64);

impl FxHasher {
    #[inline]
    fn add(&mut self, word: u64) {
        self.0 = (self.0.rotate_left(5) ^ word).wrapping_mul(K);
    }
}

impl Hasher for FxHasher {
    /// Whole 8-byte words, then the rest zero-padded (strings and other byte keys).
    #[inline]
    fn write(&mut self, bytes: &[u8]) {
        let (words, rest) = bytes.as_chunks::<8>();
        for word in words {
            self.add(u64::from_le_bytes(*word));
        }
        let mut last = [0; 8];
        last[..rest.len()].copy_from_slice(rest);
        self.add(u64::from_le_bytes(last));
    }

    /// One step for a `u64` key (the common case: numbers and packed names).
    #[inline]
    fn write_u64(&mut self, word: u64) {
        self.add(word);
    }

    #[inline]
    fn finish(&self) -> u64 {
        self.0
    }
}

pub type FxBuildHasher = BuildHasherDefault<FxHasher>;
pub type FxHashMap<K, V> = HashMap<K, V, FxBuildHasher>;
pub type FxHashSet<T> = HashSet<T, FxBuildHasher>;

#[cfg(test)]
mod tests {
    use super::*;
    use std::hash::BuildHasher;

    #[test]
    fn test_map_and_set_work() {
        let mut map: FxHashMap<&str, u32> = FxHashMap::default();
        map.insert("SHOVEL", 1);
        map.insert("LONGLONGNAMEWITHMORETHANEIGHTLETTERS", 2);
        assert_eq!(map["SHOVEL"], 1);
        assert_eq!(map["LONGLONGNAMEWITHMORETHANEIGHTLETTERS"], 2);
        let set: FxHashSet<u64> = (0..1000).collect();
        assert_eq!(set.len(), 1000);
        assert!(set.contains(&999) && !set.contains(&1000));
    }

    #[test]
    fn test_hash_is_deterministic_and_spreads() {
        let build = FxBuildHasher::default();
        assert_eq!(build.hash_one(42u64), build.hash_one(42u64));
        assert_ne!(build.hash_one(1u64), build.hash_one(2u64));
        assert_ne!(build.hash_one("ab"), build.hash_one("ba"));
    }
}
