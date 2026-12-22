# 2026-12-22: breaking power

- **Did:** one breaking power number per toy (`shared/Breaking.luau`): rarity x materials x trait x size, used by hits, workers, the book and the client state.
- **Verified by:** every `tests/*.luau`; `tests/breaking` breaks every toy with every tool; `design/economy_sim.py` (after merging PR 37 and the claw stages: done in 189.1 / 188.3 / 172.1 min).
- **Not verified:** nothing was opened in Studio; the book's new row was not seen on a screen.
- **Surprised or went wrong:** the claw test failed when the random timing game came up `path`; its helper now stops waiting once the grab is graded.
- **Docs updated:** design, traits and architecture reference, gameplay card.
