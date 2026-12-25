# Preloading pictures

Part of the [UI design system](ui.md).

`src/client/Preload.luau` loads every picture in the background from the moment the title screen starts, in the order of `src/shared/Pictures.luau`: title, play screen, UPGRADES, ITEMS, SHOP, ODDS, claw, BOOK, then the rest. Opening a window early moves its pictures to the front. PLAY never waits for it.

**Adding a picture**
- A new name or sheet in `IconIds`, `ArtIds`, `CardIds`, `ParticleIds` or `StoreIds.sheets`: nothing to do, it loads last. Name it in `Pictures.Groups` to load it with its screen.
- A new file of ids: add it to `sources` in `Pictures.luau`. `tests/preload.luau` fails on any picture id in the code that the list lacks.
- Draw it with `Icons.new`, `Icons.card` (traits and sizes), `Art.new` or `DealCard.art`: they show a stand-in while it loads. For your own ImageLabel call `Preload.cover(label, draw)`; `draw(label)` returns something finished-looking, never a blank box.
- A 3D preview: `ToyPreview.warm(id, trait)`, or `Preload.model(key, build)` for your own, makes its blocks ahead of time.

Roblox frees the texture of a picture nothing shows, even after `PreloadAsync` (staff, [DevForum](https://devforum.roblox.com/t/contentprovider-doesnt-preload-imagelabels/4039525), February 2026), so each one stays on screen as a 2 pixel dot at 0.99 transparency. All of them together are up to about 160 MB of texture (Studio read 208 MB on 12-25, before the sparse sheets were trimmed); keep new sheets at 1024 px or less and crop them to their last used cell, as the icon and card build scripts do.

**Memory switches** (`src/shared/MemorySwitches.luau`, set on `ReplicatedStorage` in Edit before Play): `MemPictures` true leaves the SHOP's deal sheets until one is drawn (off until looked at in Studio: a stand-in shows while it loads). `MemBook` false builds the BOOK's previews at join, as before (on: they are made as cards scroll near and dropped with the window).

In Studio, `StudioCheck.run("Client")` lists `Seconds_<group>` since joining, `Wait_<window>` for each window opened, and pictures still blank on screen.
