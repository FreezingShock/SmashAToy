# The toy collection cabinet

The "TOY COLLECTION" shelves on each room's right wall (area card: [map](../areas/map.md)).

- A place for every toy, a rarity to a shelf, in pages: Common to Epic, then Legendary and up. A shelf takes 11; a bigger rarity takes more shelves, and a full page (5) starts another, so new toys need no work here (`tests/collection`).
- A big glowing button each side in front turns the page for that player only: click or tap anywhere near it, a tool in hand or not (read from UserInputService: a ClickDetector is dead while a Tool is held, `taken()` keeps the tool from swinging, and anything seen in front of a button takes the press instead), or in your own room R and T (gamepad Y and d-pad up). It sinks, flashes and throws sparks; a bar of light crosses the shelves and the toys hop up behind it (0.36 s). Presses can come as fast as they like. Reduced motion skips the bar and the sway (`client/CollectionArrows`).
- A won toy stands in its best trait and size with what a whole one pays in parts, before bonuses; the rest are question marks.
- Every place has a prompt, in your own room only, that opens its BOOK page. They are offered only from in front, so they never take the key at the claw or the bank.
- The server builds only the case and writes what is won on it (`Find_<toy>`). `client/Collection` puts up the shelves and toys, and only near the room: keep it that way for phones.
- Preview (a second argument picks the page): `lune run tools/ui-preview/collection /tmp/c.json && node tools/ui-preview/world.mjs /tmp/c.json /tmp/coll`.
- Keys near the cabinet: the toys have E; the hotbar has Q, the bumpers and the d-pad's sides, so Back is T / d-pad up.
