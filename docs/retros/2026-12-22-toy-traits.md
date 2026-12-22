# 2026-12-22: toy traits and sizes

- **Did:** 12 traits and 5 sizes that apply to all 50 toys, with odds, value, saving, shelf labels, HUD tag and an odds table. Doubled prices of 500 coins or more, the design thread's retune.
- **Verified by:** `tests/traits.luau` (every look on every toy, odds, size limits, saves, a full win on the mock engine), `tests/run.luau`, a Rojo build, and renders from the game's own paint data.
- **Not verified:** Studio. Materials, particles, the glow, label size and phone frame rate have only been approximated.
- **Surprised or went wrong:** `Mock.run(module)` gives a test its own copy, so changing a table there does not reach the game; use `Mock.require`. The first values made the game 31% faster, because players pick the best of four toys.
- **Docs updated:** traits reference, design, architecture, gameplay card, decisions.
