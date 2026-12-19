# Rattle and AnTT skills

`rattle/` and `antt/` are the skills of the [Rattle](https://github.com/anthropics/rattle) repository,
copied unchanged from its commit `3237c14` (the compiler that the Rattle port builds with), under
the Apache License 2.0 that their headers state (the full text is in Rattle's `LICENSE`).

Their paths (`rattle/docs/GUIDE.md`, `antt/lib/...`) are relative to Rattle's repository. In this
repository that checkout is reached through `rattle/toolchain`, a link to its `rattle/` folder
on the build VM (see `rattle/README.md`); the same files are on GitHub at that commit.

Read `rattle/SKILL.md` (and `rattle/docs/GUIDE.md` in Rattle) before writing plain Rattle with
contracts, `antt/SKILL.md` before writing AnTT, and `rattle/references/errors.md` when a proof
check prints something unclear. Lessons from using them here: `rattle/docs/lessons.md` of this
repository.
