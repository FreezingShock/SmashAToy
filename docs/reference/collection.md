# The toy collection cabinet

The "TOY COLLECTION" shelves on each room's right wall (area card: [map](../areas/map.md)).

- A place for every toy: a rarity to a shelf, the three rarest sharing the top one. New toys find a place by themselves. Past 11 of a rarity it wraps to another shelf, so check the height (`tests/collection`).
- A won toy stands in its best trait and size with what a whole one pays in parts, before bonuses; the rest are question marks.
- Every place has a prompt, in your own room only, that opens its BOOK page. They are offered only from in front, so they never take the key at the claw or the bank.
- The server builds only the furniture and marks each place with `Find`. `client/Collection` stands the toys, and only near the room: keep it that way for phones.
- Preview: `lune run tools/ui-preview/collection /tmp/c.json && node tools/ui-preview/world.mjs /tmp/c.json /tmp/coll`.
