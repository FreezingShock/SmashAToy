# Conversations

`src/client/Talk.luau` draws a ticket (`Ticket.luau`) along the bottom with the speaker's seal and name, the answers as `Ui.button`s above its right end, and a small Leave button that fills up as the player walks off. The character stands left of the middle, clear of all of it.

- **Lines and answers** are data in `src/shared/Dialogue.luau`; its header has the rules: 90 letters a line, 19 a button, `*stars*` for one gold word, an icon of the thing the answer is about, no goodbye answers. `tests/characters.luau` checks them.
- **Answer colors**: yellow sells, lime goes or upgrades, orange tools, cyan bags, violet talk, grey back.
- **Camera angles** are `src/shared/TalkShot.luau`: `hello`, `tell`, `close`, `wide`. A node picks one with `shot`. If a wall or prop is in the way it films from the other side, then moves in.
- **Speaker's seal and color**: `icon` and `color` in `src/shared/Cast.luau`.
