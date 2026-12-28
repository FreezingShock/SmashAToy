# Proximity prompts

Every prompt uses the game's own look (`src/client/Prompts.luau`). Far away there is nothing, closer a small icon beacon pops up, in reach it opens into a card, and walking away plays it backwards.

## Add one

`Build.prompt(part, name, action, object, style, attributes?)` on the server, then handle `Triggered`. `action` is the button word, `object` the title.

A prompt made any other way needs `Style = Custom` and the `SmashPrompt` tag (without the tag it gets the card but no beacon).

## Restyle

- One kind of object: edit its preset in `src/shared/PromptStyles.luau`.
- One object: set `PromptFace`, `PromptRim`, `PromptIcon`, `PromptNotice`, `PromptLift` or `PromptBeaconLift` on the prompt.

| Preset | Face | Icon |
|---|---|---|
| claw | cyan | claw |
| capsule | pink | capsule |
| fuse | orange | fuse |
| chute | lime | worker_ticket |
| machine | lime | up |
| sell | yellow | bag |
| collection | violet | book |
| blueprint | cyan | blueprint |
| keepers | yellow | toys |
| upgrades | lime | up |
| gear | lime | up |
| toolShop | orange | hammer |
| vending | cyan | machine |
| talk | pink | chat |
| nextToy | yellow | claw |
| quickSell | yellow | coin |
| shopItem | orange | deal |
| rebirth | violet | star |
| soon | grey | lock |

## Motion

Every prompt moves the same way (`PromptBody.motion`, Nate's choice): on a computer or console it spins in and bobs, on a phone or tablet it drops in and swings. There is nothing to set per prompt.

What keeps it smooth: one frame counts for at most 1/30 s while a card arrives or leaves, so the slow frame that builds it does not eat its entrance; the spin is a third of a turn, because a faster one moves the corners too far per frame and looks like stutter at a steady 60; and the waiting sway eases in after it lands. Do not round its size to steps: it saved no time in Studio and could be seen.

## The card's looks

The SHOP's cards, in the shape of a small card: the picture on a starburst tile hanging off the left edge, the name in capitals (`DealCard.title`) on a header that runs from one side of the card to the other, under the border and behind the picture (`CardKit.band(window, height)`), a face tinted with the rim color, a pointer under it. The pieces are in `src/client/CardKit.luau` for any other card at a stand or machine; `PromptBody.tail` also points left or right. A screen under 500 tall gets the card at 0.78. A play button shows what is left of what a press spends when its prompt has a number `PromptHave` (and no price).

## A sign that becomes the card

`PromptSign` (words) on a card's lead prompt puts a sign there instead of the beacon: the card itself, rolled up to its header. It is small from afar, widens within 24 studs for a plate (`PromptSignTag`, "7 LEFT"), and unrolls into the card in reach (Nate: "expand seamlessly into the prompt"). With `PromptSignStays` the words stay as the open card's title; without it the card shows its own name. The sell stands use it, written per player by `src/client/SellSign.luau`. Shut, the header is the whole sign, words in the middle and no rail; the rail slides in once the card is opening (`CardKit.band`'s `fit`, Nate). Its color and icon may change while it is up; when the words go, an open card stays until it closes, then the beacon is back. Preview: `tools/ui-preview/sell_sign`.

## Several prompts, one card

A buyer who talks and sells has one card with a row for each: the buttons in one column, the keys in another. It is still two `ProximityPrompt`s on the server, on the **same part**, and each row works like its own prompt (key, tap, click-down).

| Attribute | On | Says |
|---|---|---|
| `PromptGroup` | every row | the same string, which joins them |
| `PromptRow` | every row | 1, 2, ... from the top |
| `PromptCard` | one | it names the card (`ObjectText`) and gives its icon and rim |
| `PromptRowIcon` | rows, optional | the small picture in the button |
| `PromptPriced`, `PromptPrice`, `PromptAfford` | rows, optional | room for a price, the price, and whether it can be paid |
| `PromptHave` | a play's row | how many tickets, capsules or fuses are left |
| `PromptLabel` | the card's, optional | a job label beside the name (skill `make-label`) |
| `PromptCovers` | the card's, optional | the character model whose overhead name hides while the card is open |

A walk-in shop's stand (`PromptShop` on the prompts) has a big price band between the name and the buttons: `ShopBig` (coins) or `ShopStatus` (words), `ShopNote`, `ShopAfford`, all on the card's lead prompt and written per player by `src/client/ShopStands.luau`. E buys and F buys as much as the coins allow.

Shared today: the buyers and shopkeepers (`shareCard` in `src/server/Npcs.luau`). A prompt with `UpgradeCard` gets [the upgrade card](upgrades-window.md#the-card-you-walk-up-to) instead of one of these; it keeps its beacon and outline, and moves the same. A row with a `PromptRowIcon` shrinks a long price to fit.

Give the rows different `KeyboardKeyCode` and `GamepadKeyCode` (Roblox offers one prompt per button) and the same `MaxActivationDistance`. `ActionText` and `PromptFace` are reread every frame, so a price can change live and a row can turn `grey`.

## Rarity and pixel frames

The card wears the game's drawn pixel border (the `card` picture). Set `PromptRarity` to a rarity
name on a prompt and it shows that rarity on its own pixel plate, with the border, pointer and key
skirt in the same color. The prompts at the claw machine and its stand get it from `World.skinClaw`, so it always
matches the machine.

## Keycap

`src/client/KeyCap.luau` is the one key drawn on screen. Use it wherever a key is shown.

```lua
local cap = KeyCap.new({ parent = row, text = "1", size = 40, accent = Theme.Faces.pink[3] })
cap.bind({ Enum.KeyCode.One }) -- follows the real key until the cap is destroyed
cap.press("mouse"); cap.release("mouse") -- or drive it yourself
cap.tap() -- one quick click
```

`kind` is `"key"`, `"pad"` (round, controller colors) or `"touch"`. `onDown(down)` lets a button
press in along with its key, as the prompt's action button does. A cap is never drawn under 34 px
(a smaller `size` is raised to it), so leave that much room. With Reduce Motion on it moves
without the animation.

## Behaviour

- Hide them all while another screen is up: `Prompts.setHidden("yourKey", true)`, then `false`. Do not set `ProximityPromptService.Enabled`, which is rewritten every frame.
- Two prompts on one part with different keys and no `PromptGroup` stack their cards.
- Roblox offers the nearest prompt for each key on its own, so of two close things one can win E and the other F. `Prompts.settleKeys` closes the card that lost a key, so two cards never both ask for E.
- A `Tier` attribute above the player's unlocked tier shows the grey lock and `UNLOCK`.
- Other players' rooms and unclaimed rooms show nothing.
- At most four beacons, the nearest first.
- No beacons at all while any card is up: a nearer beacon would draw over it.
- On a phone a card is moved up in screen pixels so the guide card and hotbar (`HudLayout`) never cover it.

**On a phone the card wins the corner.** `Hud.giveWay` hides the chat, bell and menu buttons while an open card (`Prompts.covers`, `UpgradeCard.covers`) lies over them.
