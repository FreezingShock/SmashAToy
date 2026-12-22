# Architecture

`default.project.json` maps `src/shared` to ReplicatedStorage, `src/server` to ServerScriptService `src/client` to StarterPlayerScripts, and `assets/models` to ReplicatedStorage.Assets.

| Module | Job |
|---|---|
| `src/shared/Economy.luau` | Money, health, timing numbers |
| `src/shared/Breaking.luau` | A toy's breaking power: the one place toughness is worked out |
| `src/shared/Config.luau` | Sizes, debris caps, claw layout and timing |
| `src/shared/Rules.luau` | Pure rules: saved data, buying, selling, grading |
| `src/shared/VoxelGrid.luau` | Pure voxel carving, merging, falling parts |
| `src/shared/Reactions.luau` | Pure: the pad toy's moods and where its painted eyes are |
| `src/shared/Frenzy.luau` | Pure: the smash meter and its 6 second frenzy |
| `src/server/Mood.luau` | Draws the changed eyes, or a mood bubble, on the pad toy |
| `src/client/React.luau` | Wobble, trembling and squeaks, on this player's screen only |
| `src/client/Ticket.luau` | The ticket look shared by the pop-ups and the toy's health bar |
| `src/client/Meter.luau` | Fills the smash meter row in the health bar, frenzy countdown |
| `src/shared/Cuts.luau` | Pure: which voxels each tool takes (ball, tunnel, slice, scatter and so on) |
| `src/shared/AttackPose.luau`, `src/shared/Attacks/`, `src/client/Attack.luau` | Attacks: reads the data; one file of data per weapon; plays it on every nearby character, see [attacks](attacks.md) |
| `src/client/Rig.luau`, `Chain.luau`, `Prop.luau`, `src/client/Attacks/` | Posing R6 and R15 bodies; a stick on a chain; a loose copy of a weapon; each weapon's own effects |
| `src/server/ToolView.luau` | Builds the held weapon, its moving groups on Motor6Ds |
| `src/server/init.server.luau` | Sessions, smashing, remote handlers |
| `src/shared/Claw.luau` | Pure: what is in the claw machine, what the claw touches, aim |
| `src/shared/Drift.luau`, `src/client/Drift.luau` | The arrow cards that push the claw before it drops: pure rules; the cards, flights and brace on screen |
| `src/server/ClawGame.luau` | Claw machine: stock, fee, grab, grade, win |
| `src/server/ClawUpgrade.luau`, `src/client/ClawUpgrade.luau` | Upgrades at the sign: price, swap, sign text; the show and its camera |
| `src/shared/ClawMorph.luau` | Pure: where every cube of an upgrade is at a moment |
| `src/client/Machine.luau` | Finds a room's claw machine on the client, and says when all of it has loaded |
| `src/client/Pace.luau` | Whether the device is slow, so effects go easy |
| `src/client/ClawIdle.luau` | Plays the moving parts and lights of claw machines nearby |
| `src/shared/Grip.luau` | Pure: the three timing games (rings, circles in order, trace a path): what is laid out, and how a hit is judged |
| `src/client/ClawGame.luau`, `ClawHud.luau`, `Motion.luau` | The claw as played: toys, steering, camera, lift and fall; its screen; easing |
| `src/client/Grips.luau` | The timing games as drawn and played by mouse, touch, keys and gamepad |
| `src/client/Reveal.luau`, `RevealCards.luau`, `RevealLight.luau` | The prize reveal: the scene; its name ribbon and side cards; its own lighting, put back on close |
| `src/shared/ToyStyle.luau`, `src/client/ToyModel.luau` | How a voxel box looks, with its trait; a toy drawn on one client from few parts |
| `src/server/World.luau` | Builds the hall (spawn, belts, shops) and the six rooms from `MapLayout.json` |
| `src/server/SmashPad.luau` | The main smash pad: deck, light masts, debris fence |
| `src/server/SellStand.luau` | The sell stand in each room's corner: the buyer's counter, vault, marquee and money, with its Sell prompt |
| `src/server/Stations.luau` | Worker smash stations and their lights; what is broken there belongs to the workers code |
| `src/server/Shops.luau` | The walk-in tool and bag shops: a stand and prompt for every item in `Tools` and `Bags` |
| `src/server/ToyView.luau` | Turns a voxel grid into parts and updates it |
| `src/shared/Traits.luau` | Pure: random toy traits and sizes, see `docs/reference/traits.md` |
| `src/shared/Aura.luau`, `src/client/Auras.luau` | Glow, particles and shelf label of a trait; its animation |
| `src/shared/Odds.luau` | Pure: every toy, trait and size chance as exact percentages, and how to round them |
| `src/client/ClawMenu.luau` | PRIZES: pick a machine, see its toys and all the odds, pay and play |
| `src/server/Loose.luau` | Loose pieces, per-player cap, pickup |
| `src/server/Save.luau` | Opens and closes a player's save: load, refuse, release |
| `src/server/Vendor/ProfileStore.luau` | Third-party save library, unmodified ([ProfileStore](https://github.com/MadStudioRoblox/ProfileStore), Apache-2.0, fetched 2026-12-22): session lock, autosave, shutdown write |
| `src/server/Build.luau` | Part helper |
| `src/client/Map.luau` | Moving arrows on the hall belts |
| `src/server/Npcs.luau` | Places the characters, runs conversations and the hall parts cart |
| `src/shared/Cast.luau` | Every character and the avatar builder, workers included |
| `src/shared/Dialogue.luau` | Every conversation as data |
| `src/shared/TalkShot.luau` | A conversation's camera angles, as pure math |
| `src/client/Talk.luau` | Speech bar, answer buttons, keys, camera moves |
| `src/client/Actors.luau` | Character animation from the `CastAct` attribute |
| `src/shared/MapLayout.json` | Every position and size on the arcade map |
| `src/server/ModelLoader.luau` | Spawns a catalogued model, or the asset swapped in for it |
| `src/shared/Models/Catalog.luau` | Every non-toy model, see `docs/reference/models.md` |
| `src/shared/Codex.luau` | Collection book: sets, set rewards, what to aim for next |
| `src/client/Book.luau` | The book screen (toys, tools, machines) |
| `src/shared/Rarity.luau` | The seven rarities and their colours |
| `src/client/init.client.luau` | Tools, guidance beam, messages from the server |
| `src/client/Hud.luau` | HUD, tool slots, claw bar, pop-ups, which window is open |
| `src/client/ToyHud.luau`, `HudParts.luau`, `src/shared/HudLayout.luau` | The health bar of the toy on the pad; the coin counter and menu tray; where everything on the play screen sits |
| `src/client/Quest.luau`, `src/shared/Goals.luau` | The guide card (next step, loop, next unlock) and the rules behind its words |
| `src/shared/Notices.luau`, `src/client/Popups.luau` | Every kind of pop-up as data; the ticket and the marquee that show them |
| `src/shared/Badges.luau`, `art/ui/badges.py` | Which badge shape goes behind an icon, for every screen; the drawings |
| `src/client/Hotbar.luau`, `Inventory.luau` | The bag meter and tool slots along the bottom; the backpack window with the bag summary, toys, bags and tools |
| `src/client/Menu.luau`, `src/client/Panels.luau` | Title screen; prize shelf and settings windows |
| `src/shared/Store.luau`, `StoreIds.luau`, `DealSheet.luau` | Robux catalog and rules; Roblox ids; where each picture is |
| `src/server/Checkout.luau` | Robux purchases: prompts, receipts, passes, boost time |
| `src/client/Shop.luau`, `Upgrades.luau`, `SectionWindow.luau`, `DealCard.luau`, `Prices.luau`, `Rich.luau` | SHOP (Robux only); UPGRADES (coins only); the window both are built on; one deal's card; live Robux prices; colored words |
| `src/client/Prompts.luau`, `src/client/PromptAnim.luau`, `src/shared/PromptStyles.luau` | Custom proximity prompts, their motion and per-object styles |
| `src/client/Pixel.luau` | Stepped (pixel) boxes built from frames |
| `src/client/Tag.luau` | The pixel label for rarity, trait, size, bonus, name and badge |
| `src/client/KeyCap.luau` | The key on screen that clicks down with its real key |
| `src/client/Theme.luau`, `Ui.luau`, `Icons.luau` | UI design system: colors, fonts and text effects; buttons and cards; voxel icons |
| `src/shared/Pictures.luau`, `src/client/Preload.luau` | Every picture in the order players need it; loads and keeps them, with stand-ins meanwhile |
| `src/client/Fx.luau` | Sounds, shake |
| `src/client/Particles.luau` | Every particle, see [particles](particles.md) |
| `src/shared/Shots/` | What weapons shoot, throw and drop: one file of pure math per weapon, and `Kit.luau` |
| `src/client/Shots.luau` | Plays those with real parts; `Shots.launch` |
| `src/client/Anim.luau` | All UI animation and reduced motion |
| `src/shared/Tiers.luau`, `Models/TierLook.luau`, `Outfit.luau` | The six tiers; how weapons and gear look at each; what workers wear at each |
| `src/client/UpgradeStage.luau`, `src/shared/UpgradeShow.luau`, `Models/GearModels.luau` | The podium in UPGRADES and its animations; their math; what gear looks like there |
| `src/shared/Workers.luau` | Hired workers: levels, prices and hiring rules |
| `src/server/Crew.luau` | What each worker does; publishes walk legs and actions |
| `src/client/NameTags.luau` | Stops overhead name tags growing when the camera is close |
| `src/client/WorkerView.luau` | Builds the workers from `Cast`, walks them and gives them tools |
| `src/server/StationWork.luau` | What a worker breaks at its station |
| `src/shared/Settings.luau`, `src/client/Settings.luau` | What the settings menu offers; the player's choices, saved as `data.settings` |

Flow: the client sends requests on the `ToServer` remote, the server checks them and changes state, and replies on `ToClient`. The client only draws.

Past the per-player debris cap, new voxels and their value are folded into an existing piece, so nothing is lost.

`src/shared/StudioCheck.luau` runs the checks in `src/shared/StudioChecks/` during a Studio playtest.

## Testing

`tests/run.luau` checks rules, saves (`tests/saves.luau`) and every toy, then boots server and client on `tests/mock.luau`. `tests/traits.luau` does the same for traits and sizes, `tests/claw.luau` for the claw machine, playing it through its real keys, `tests/shop.luau` for the Robux shop, and `tests/upgrades.luau` for tiers, levels and UPGRADES. `tools/claw/film.luau` records such a game and `tools/claw/render.mjs` draws it, to see it without Studio. None can simulate physics, rendering or real input.

## Interface

The look follows the [UI design](https://claude.ai/artifact/8snJYksyhZADdL6WU3opUi). Put new text effects in `Theme.luau`, never inline. Two layouts: 1280x720, and 844x390 when the screen is under 500 px tall, each scaled to fit. Icons are voxel pixel art drawn in ViewportFrames, so no image uploads. `PRIZES` can browse and unlock anywhere, but the server only starts a claw game within 16 studs of the machine.
