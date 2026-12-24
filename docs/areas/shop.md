# Shop

The SHOP window (Robux only), the UPGRADES window (coins only), passes, products, bundles, deals and receipts.

**Read:** [shop](../reference/shop.md); [pop-deals](../reference/pop-deals.md) for deals that pop up; [shop-art](../reference/shop-art.md) for pictures; [shop-launch](../reference/shop-launch.md) to put it on sale; [ui](../reference/ui.md) for screens.

**Check:** `bash tools/test.sh shop deals gifts reveal upgrades gear_stands buy_words run`
**Check:** `bash tools/test.sh shop gifts charges upgrades gear_stands buy_words run`
**Read:** [shop](../reference/shop.md); [upgrades-window](../reference/upgrades-window.md) for UPGRADES and gear; [shop-art](../reference/shop-art.md) for pictures; [shop-launch](../reference/shop-launch.md) to put it on sale; [ui](../reference/ui.md) for screens.

**Check:** `bash tools/test.sh shop gifts charges reveal claw upgrades gear_stands buy_words run`

## Rules

- Nate approves anything that goes on sale, gets a price or is uploaded to Roblox. Nothing is on sale while `Store.Open` is false.
- Never sell what does not exist: mark it `soon`.
- Robux in SHOP, coins in UPGRADES, never mixed (Nate).
- A coin button says what you get and shows the price beside it with the coin (Nate): "BUY 1 LEVEL", "BUY 1 TIER + 2 STAGES", never a bare number. A buy that passes a tier and reaches the top says "BUY ALL" (`BuyWords.upTo`). Words from `BuyWords`; windows use `BuyButton`, prompts `PromptPriced`, `PromptPrice` and `PromptAfford` through `World.priceButton`. A new machine gets the window buttons by adding its `Machine` to `ClawPath`.
- Every purchase and gift opens the full-screen reveal, never a ticket at the top (Nate). `Checkout.celebrate` starts it; nothing else has to.
- SHOP is one endless page; a gift only goes through BUY NOW, to someone on the server (Nate).
- Anything that changes a random chance says it in numbers before it is bought, and every ODDS list shows this player's chances now (`state.luck`).
- After changing any item, run `lune run tools/shop_launch`: it rewrites the tables of names, prices and texts Nate makes the passes and products from.
- After changing a coin pack or its growth, run `python3 design/pack_minutes.py`: it shows how many minutes of play each pack is worth on every machine.
- Deals grow by the coins inside, never by price, and only with coins earned by playing.
- Something bought to use once is a charge (`Store.Charges`): it is spent only when it lands, pays what smashing by hand pays, never fills the smash meter and never gives a fuse.
- Deals pop up while playing (Nate): a small card slides in, and only a press or being short on coins opens the whole screen. The card's bar is its own time, never the offer's. Times and limits are Nate's, in `PopupDeals.luau`; no other price buttons on the play screen.
- Something bought to use once is a charge (`Store.Charges`): it is spent only when it lands. A bomb pays what smashing by hand pays and never fills the smash meter. Buying a Frenzy never gives a fuse; a meter filled by smashing during it does, and adds its seconds.
- No price buttons on the play screen (Nate): Robux is spent in SHOP. The First Smash Kit card is the one exception, once ever, after the first sale.
- Recheck Roblox's rules in the reference before each launch.

## Lessons

- Tests press every card, not one per screen: the old upgrades screen crashed on one deal.
- On a phone, plates on small pictures cover the picture or the text: put the word beside the name.
- Every row of the page has a key and a sign. Anything new a card shows must be in `DealCard.sign`, or it stays as it was.
- `CanvasPosition` is in real pixels, sizes in the window's own: go through `pixels()`.
- Roblox can't sell for someone else or sell a cart: gifts have their own products and the cart opens one window at a time.
- A test that buys something has a reveal over the screen, and pop-ups wait behind it: press it away first (`dismiss` in `tests/shop.luau`).
- The mock hands the client the server's own tables, so keep numbers, not tables, when comparing before and after.
- `lune run tools/ui-preview/shop_plan <out.json>` draws the quick buys, item pages and USE buttons; the `act-` screens want a picture behind them.
- Uploaded picture sheets must not change: new pictures go on new sheets at the end (`LATER_SQUARE`, `LATER_WIDE` in `art/shop/deals.py`).
- `lune run tools/ui-preview/popdeals <out folder>` draws every pop-up deal and films one sliding in and opening.
- To see UPGRADES move, film it: `lune run tools/ui-preview/upgrades <out.json>`, then `popups.mjs`. `tiers` instead of a film draws everything at every tier. It showed boxes floating around a round part and a flat disc seen edge on.

## Gaps

- The shop waits for the list under "Before it opens" in the reference.
- Unfinished passes and First Boom Kit are `hidden` until they are built; three more say COMING SOON. Prices are first guesses.
- A visitor cannot use a Mini Nuke or Frenzy on somebody else's toy: only on their own pad.
- No real purchase or gift has been made, and gamepad selection has not been tried. Gifts need two players in Studio.
- The cart icon is drawn in `Icons.luau`; it is not on a sheet yet.

## Files

| File | Job |
|---|---|
| `src/client/Messages/Money.luau` | Server messages: sold, bought, cart, friends |
| `src/server/Features/Upgrades.luau` | Messages: buying gear, weapons and levels |
| `src/server/Features/Robux.luau` | Messages: a Robux price; joins Checkout to saves |
| `src/shared/Store.luau` | The Robux catalog and who can buy what |
| `src/shared/StoreIds.luau` | Roblox ids and picture sheets |
| `src/shared/DealSheet.luau` | Generated: where each picture is |
| `src/server/Checkout.luau` | The only place Robux turns into things |
| `src/client/PurchaseReveal.luau` | What was bought, on the whole screen: the queue, and when one may play |
| `src/server/Features/Charges.luau` | Message: using a Mini Nuke, Frenzy or Confetti Pop that was bought |
| `src/shared/PopupDeals.luau` | Pure: which deal pops up at which moment, and how often |
| `src/client/Deals.luau` | Pop-up deals: watches the moment, shows the card, opens the whole screen |
| `src/client/DealPopup.luau` | Draws both: the small card and the whole screen |
| `src/client/RainbowClaw.luau` | The Rainbow Claw pass: colors on every marked claw |
| `src/client/Shop.luau` | The SHOP window: the long page, its drawers, what opens over it |
| `src/client/ShopItem.luau` | An item's page: for me or a friend, buy, cart |
| `src/client/ShopCart.luau` | The cart and its page |
| `src/client/ShopParts.luau` | Tiles, ribbons and strips |
| `src/client/Shine.luau` | Glints, sparkles, motes, running lights, bursts |
| `src/client/Upgrades.luau` | The UPGRADES window |
| `src/client/UpgradeStage.luau` | The podium in UPGRADES and ITEMS, and its animations |
| `src/server/GearStands.luau` | The Arcade furniture gear stands on, its plates and prompts |
| `src/client/GearStands.luau` | The gear on it: turns to you, upgrades, prices on the prompts |
| `src/client/Podium.luau` | The podium, and a thing in its plain parts |
| `src/shared/GearInfo.luau` | Each gear's name, icon and look at a level |
| `src/shared/UpgradeShow.luau` | Pure: how a thing is fitted to the podium, and the camera |
| `src/shared/Tiers.luau` | The six tiers |
| `src/client/SectionWindow.luau` | The window UPGRADES and ITEMS are built on |
| `src/client/DealCard.luau` | One deal's card |
| `src/shared/BuyWords.luau` | Pure: what a coin button says it buys |
| `src/client/BuyButton.luau` | A window's coin button: the words, and the price under them |
| `src/client/Prices.luau` | Live Robux prices |
| `src/client/Rich.luau` | Colored words in a sentence |
| `art/shop/` | Draws the pictures |
