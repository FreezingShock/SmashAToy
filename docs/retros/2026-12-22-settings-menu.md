# 2026-12-22: settings menu

- **Did:** settings window (sound, shake, particles, flashing, shadows, glow, guide), saved with the player. The gear now opens it.
- **Verified by:** `lune run tests/run`, the docs check and a Rojo build.
- **Not verified:** anything in Studio: layout, phone size, sound volume, shadows, glow rebuild.
- **Surprised or went wrong:** the saves branch conflicted with the base in `src/shared/Rules.luau`; both sides kept.
- **Docs updated:** UI card, architecture.
