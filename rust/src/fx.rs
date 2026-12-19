//! Fast, non-cryptographic hashing for `HashMap` / `HashSet`, re-exported from the `rustc-hash`
//! crate (rustc's `FxHasher`). The default `SipHash` resists hash-flooding attacks, which our own
//! puzzle inputs don't need. Used only by the `best::` variants; the reference algorithms of the
//! repo's `docs/algorithms.md` keep the standard `HashMap`.

pub use rustc_hash::{FxBuildHasher, FxHashMap, FxHashSet, FxHasher};
