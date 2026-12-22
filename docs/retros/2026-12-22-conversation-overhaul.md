# 2026-12-22: conversation overhaul

- **Did:** rebuilt the talk screen from the shared ticket and buttons, rewrote every line, four camera angles that avoid walls, a Leave button that shows walking off, a gliding camera return.
- **Skills followed:** build-screen, retro
- **Verified by:** `tests/talk`, `tests/run`, the other suites, and pictures of all seven characters over the real map at desktop and phone size.
- **Not verified:** nothing seen in Studio yet.
- **Surprised or went wrong:** the old camera stood 8 studs away and aimed below the head, so the box cut Penny at the waist; nobody had pictured the box over the map. A sale amount ran into its label until it was rendered.
- **Docs updated:** reference/ui, reference/architecture, areas/ui.
