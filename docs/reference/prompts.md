# Proximity prompts

Every prompt uses the game's own look (`src/client/Prompts.luau`). Far away there is nothing, closer a small icon beacon pops up, in reach it opens into a card, and walking away plays it backwards.

## Add one

`Build.prompt(part, name, action, object, style, attributes?)` on the server, then handle `Triggered`. `action` is the button word, `object` the title.

A prompt made any other way needs `Style = Custom` and the `SmashPrompt` tag (without the tag it gets the card but no beacon).

## Restyle

- One kind of object: edit its preset in `src/shared/PromptStyles.luau`.
- One object: set `PromptFace`, `PromptRim`, `PromptIcon`, `PromptEnter`, `PromptIdle`, `PromptNotice`, `PromptLift` or `PromptBeaconLift` on the prompt.

| Preset | Face | Icon | Arrives by | While waiting |
|---|---|---|---|---|
| claw | cyan | claw | drop | swing |
| sell | yellow | bag | toss | wiggle |
| upgrades | lime | up | rise | pulse |
| gear | lime | the gear's own | rise | pulse |
| toolShop | orange | hammer | spin | bob |
| vending | cyan, rarity rim | machine | bounce | bob |
| talk | pink | chat | pop | bob |
| quickSell | yellow | coin | toss | wiggle |
| shopItem | orange | deal | pop | bob |
| soon | grey | lock | slide | still |

## Rarity and pixel frames

The card wears the game's drawn pixel border (the `card` picture). Set `PromptRarity` to a rarity
name on a prompt and it shows that rarity on its own pixel plate, with the border, pointer and key
skirt in the same color. The claw machine's prompt gets it from `World.skinClaw`, so it always
matches the machine.

## Keycap

`src/client/KeyCap.luau` is the one key drawn on screen. Use it wherever a key is shown.

```lua
local cap = KeyCap.new({ parent = row, text = "1", size = 30, accent = Theme.Faces.pink[3] })
cap.bind({ Enum.KeyCode.One }) -- follows the real key until the cap is destroyed
cap.press("mouse"); cap.release("mouse") -- or drive it yourself
cap.tap() -- one quick click
```

`kind` is `"key"`, `"pad"` (round, controller colors) or `"touch"`. `onDown(down)` lets a button
press in along with its key, as the prompt's action button does. With Reduce Motion on it moves
without the animation.

## Behaviour

- Hide them all while another screen is up: `Prompts.setHidden("yourKey", true)`, then `false`. Do not set `ProximityPromptService.Enabled`, which is rewritten every frame.
- Two prompts on one part with different keys stack their cards.
- A `Tier` attribute above the player's unlocked tier shows the grey lock and `UNLOCK`.
- Other players' rooms and unclaimed rooms show nothing.
- At most four beacons, the nearest first.
