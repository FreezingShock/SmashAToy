# 2026-12-22: claw machine overhaul

- **Did:** rebuilt the claw machine, its game and the reveal; plays cost coins; added a tool that films the real client.
- **Verified by:** `tests/run`, `tests/traits`, `tests/claw`, the Rojo build, and rendered frames at 1280x720 and 844x390.
- **Not verified:** anything in Studio: steering feel, camera, touch, gamepad, frame rate, sounds, how lights and particles look.
- **Surprised or went wrong:** the tests spent most of their time in class lookups of the mock engine; caching them made the claw test 20 times faster. The kept pit slowed the economy by about 20% until two plain toys were swapped after a win.
- **Docs updated:** design, architecture, models, traits, gameplay card, decisions.
