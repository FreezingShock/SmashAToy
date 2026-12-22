# Ticket health bar

- **Asked:** make the toy health bar match the pop-ups, with fewer segments, a hits-left counter and the toys waiting.
- **Built:** `Ticket.luau` (shared look, taken out of `Popups.luau`), a new `ToyHud.luau`, `toy.core` and `toy.lastHit` from the server.
- **Found:** the old bar counted the Core as health, so it never reached zero before the toy was smashed.
- **Learned:** preview every rarity; one color hides contrast problems the others have.
- **Not tested:** Studio, at any size.
