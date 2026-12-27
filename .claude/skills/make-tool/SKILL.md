---
name: make-tool
description: Add or change a smashing tool or weapon. Use when the task mentions weapons, tools, tool feel, cuts or tool prices.
---
# Make a tool

First load `freezingnexus:feel` with the Skill tool, when it is listed.

1. Add the entry to `src/shared/Tools.luau` (price, power, timing, `kind`, `cut`) and its held model to `src/shared/Models/Tools/<id>.luau`.
   Its attack goes in `src/shared/Attacks/<id>.luau`, special effects in `src/client/Attacks/<id>.luau`: read `docs/reference/attacks.md`, then film it.
2. Give it its own break pattern in `src/shared/Cuts.luau` if no existing one feels like it.
3. Give it an icon (skill `make-icon`) and check the collection book shows it.
4. Prices and unlock pace belong to the game design thread: ask for numbers, then apply them.
5. A tool that shoots, throws or drops something gets a file in `src/shared/Shots/`. Film any tool (`docs/guides/previews.md`) and look at it. A new attack or cutscene starts with [looks](../../../docs/guides/looks.md).
6. `bash tools/test.sh run toys attacks shots`; check the hotbar still fits a phone screen.

## Lessons

- Tools change break speed only, never what parts sell for.
- A weapon with no Tool instance (Fists) needs `client/AutoAim`, `Attack`, the server's `holds` and the test suites to treat empty hands as it.
- Eight tools first felt like one hit with different numbers: draw one hit of each side by side.

## Improve this skill

Fix any step here that was wrong, slow or missing, and a lesson that no longer holds, in the same branch ([how](../../../docs/improvement.md#improving-a-skill)).
