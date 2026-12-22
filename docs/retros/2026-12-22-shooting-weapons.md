# 2026-12-22: shooting weapons

- **Did:** models, attacks, flights and blasts for the zap rod, blaster, dynamite, anvil, disc, rocket, black hole and nuke. `Fx.launch` and `Fx.explode` are gone; `client/Shots.luau` replaces them.
- **Verified by:** every test suite, and films of all eight on an R15 body from the game's own code.
- **Not verified:** nothing seen in Studio: frame rate on a phone, how bright neon looks with bloom, the sounds, other players' view.
- **Surprised or went wrong:** the gun kicked away from its own bolt until the shot followed the muzzle; big single-colour fire blocks looked flat until each cooled at its own pace.
- **Docs updated:** attacks, architecture, particles, gameplay card, make-tool skill.
