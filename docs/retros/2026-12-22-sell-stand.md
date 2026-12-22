# 2026-12-22: sell stand

- **Did:** rebuilt each room's sell counter as a corner bank (`SellStand.luau`); it now moves out with the side wall, buyer included.
- **Verified by:** the test suites, `tests/sell_stand`, `tools/greybox/check.py`, and a three.js render.
- **Not verified:** anything in Studio (materials, lights, talk camera, prompts, phone frame rate).
- **Surprised or went wrong:** money piled behind the vault wall was invisible from the room; it moved to towers beside the vault after looking at the render.
- **Docs updated:** architecture, map card, decisions.
