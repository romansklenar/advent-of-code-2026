//! Fast, non-cryptographic hashing for `HashMap` / `HashSet`, re-exported from the `rustc-hash`
//! crate (rustc's `FxHasher`). The default `SipHash` resists hash-flooding attacks, which our own
//! puzzle inputs don't need. Used only by the `best::` variants (the reference algorithms of the
//! repo's `docs/algorithms.md` keep the standard `HashMap`): days 5, 7 and 10, and the fallbacks for
//! large IDs of days 1 and 6.
//!
//! Until 2026-12-13 this module held a hand-written copy of the hasher (74 lines with tests);
//! the comparison with a human-written solution (`docs/lessons.md`, section 6) showed that a
//! well-known crate does the same job.

pub use rustc_hash::{FxBuildHasher, FxHashMap, FxHashSet, FxHasher};
