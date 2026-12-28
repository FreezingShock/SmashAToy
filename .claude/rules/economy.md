---
paths:
  - "src/shared/Economy.luau"
  - "design/**"
---
# Economy

- `src/shared/Economy.luau` is the truth. `design/economy_sim.py` keeps its own copy, so change both, run `python design/economy_sim.py`, and put the new pacing numbers in `docs/reference/design.md`.
- `python3 tools/check_docs.py` fails if the two copies disagree.
