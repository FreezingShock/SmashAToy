# Shop

The SHOP window (Robux only), the UPGRADES window (coins only), passes, products, bundles, deals and receipts.

**Read:** [shop](../reference/shop.md); [pop-deals](../reference/pop-deals.md) for deals that pop up; [sell-instantly](../reference/sell-instantly.md); [upgrades-window](../reference/upgrades-window.md) for UPGRADES and gear; [shop-art](../reference/shop-art.md) for pictures; [shop-launch](../reference/shop-launch.md) to put it on sale; [ui](../reference/ui.md) for screens.

**Check:** `bash tools/test.sh shop deal_facts deals gifts charges passes pass_hits pass_effects instant_sell prompts reveal claw upgrades gear_stands buy_words run`

## Rules

- Nate approves anything that goes on sale or gets a price. `Store.Open` is the switch for all sales.
- Never sell what does not exist: mark it `soon`.
- What an item gives is an icon, an amount and a word or two, never a sentence (Nate): `DealFacts`, from the perk or contents. `about` is the few words after it, 32 letters at most. The name is the loudest text: `DealCard.title`
- Robux in SHOP, coins in UPGRADES, never mixed (Nate).
- A coin button says what you get and shows the price beside it with the coin (Nate): "BUY 1 LEVEL", never a bare number. A buy that passes a tier and reaches the top says "BUY ALL" (`BuyWords.upTo`). Words from `BuyWords`; windows use `BuyButton`, prompts `PromptPriced`, `PromptPrice` and `PromptAfford` through `World.priceButton`. A new machine adds its `Machine` to `ClawPath`.
- Every purchase and gift opens the full-screen reveal, never a top ticket (Nate). `Checkout.celebrate` starts it.
- SHOP is one page. Gifts are parked (`Store.Gifting`, Nate). Show prices from `Prices`, never a discount worked out here.
- Anything changing a random chance says so in numbers before it is bought, and every ODDS list shows this player's chances now (`state.luck`).
- After changing any item, run `lune run tools/shop_launch` (launch tables), then `python3 tools/shop_check.py`.
- Deal coins are minutes of income (`income`). After a change run `python3 design/pack_minutes.py`.
- Deals grow by the coins inside, not price, with the newest claw machine (`data.tier`).
- Deals pop up while playing (Nate): a small card slides in, and only a press or being short on coins opens the whole screen. The card's bar is its own time, never the offer's. Times and limits: `PopupDeals.luau` (Nate); no other price buttons on the play screen.
- A use-once purchase is a charge (`Store.Charges`), spent only when it lands. A bomb pays what smashing by hand pays and never fills the smash meter. Buying a Frenzy never gives a fuse; a meter filled by smashing during it does, and adds its seconds.

## Lessons

- Anything new a card shows must be in `DealCard.sign`, or it stays as it was.
- `CanvasPosition` is in real pixels: go through `pixels()`.
- Roblox can't sell for someone else or sell a cart: gifts have their own products and the cart opens one window at a time.
- Short on coins opens a deal, in tests too: press NoThanks. `Deals` asks `UpgradeCard.open()`, which `HudLayout` doesn't know.
- A test that buys has a reveal up: press it away.
- A crossed-out price is `Struck.text`, as Roblox's `<s>` reads as an underline.
- A pass whose words change fails `tests/pass_effects.luau` until what it promises is measured.
- A new machine must play from afar too: `actions.roll`, `Reach`, `RANGE` in `Hud`, `STANDS` in `Guide`.
- Never change an uploaded picture sheet: add new ones at the end (`LATER_SQUARE`, `LATER_WIDE` in `art/shop/deals.py`).
- `lune run tools/ui-preview/popdeals <out folder>` draws and films the pop-up deals.
- Film UPGRADES: `tools/ui-preview/upgrades`, then `popups.mjs`.
- `lune run tools/ui-preview/shop_plan <out.json>` draws the shop, item pages, USE buttons (`burger_frog plus`: Roblox Plus).

## Gaps

- The shop is open. Open launch checks are in the reference.
- Unfinished passes are `hidden` or COMING SOON.
- A visitor can use a Mini Nuke or Frenzy only on their own pad.
- Gifts (two players) and gamepad selection are untried in Studio.
- Studio: `NoPasses` owns no pass, `PlusTest` shows Roblox Plus prices ([studio](../guides/studio.md)).

## Files

| File | Job |
|---|---|
| `src/client/Messages/Money.luau` | Server messages: sold, bought, cart, friends |
| `src/server/Features/Upgrades.luau` | Messages: buying gear, weapons and levels |
| `src/server/Features/Robux.luau` | Messages: a Robux price; joins Checkout to saves |
| `src/shared/Store.luau` | The Robux catalog and who can buy what |
| `src/shared/DealFacts.luau` | Pure: what an item gives, as short facts |
| `src/shared/StoreIds.luau` | Roblox ids and picture sheets |
| `src/shared/DealSheet.luau` | Generated: where each picture is |
| `src/server/Checkout.luau` | The only place Robux turns into things |
| `src/client/PurchaseReveal.luau` | What was bought, on the whole screen: the queue, and when one may play |
| `src/server/Features/Charges.luau` | Message: using a Mini Nuke, Frenzy or Confetti Pop that was bought |
| `src/shared/PopupDeals.luau` | Pure: which deal pops up at which moment, and how often |
| `src/client/Deals.luau` | Pop-up deals: watches the moment, shows the card, opens the whole screen |
| `src/client/DealPopup.luau` | Draws both: the small card and the whole screen |
| `src/shared/InstantSell.luau` | Pure: Sell Instantly: the free sales, when it is on, its words |
| `src/server/InstantSell.luau` | Walking up to a sell stand sells; counts the free ones |
| `src/client/SellSign.luau` | What the sign over a sell stand says to this player |
| `src/server/Reach.luau` | ROLL ANYWHERE: playing from far off |
| `src/client/RainbowClaw.luau` | The Rainbow Claw pass: colors on every marked claw |
| `src/client/Shop.luau` | The SHOP window: the long page, its drawers, what opens over it |
| `src/client/ShopItem.luau` | An item's page: for me or a friend, buy, cart |
| `src/client/ShopCart.luau` | The cart and its page |
| `src/client/ShopParts.luau` | Tiles, ribbons and strips |
| `src/client/ShopTab.luau` | The section buttons |
| `src/client/Shine.luau` | Glints, sparkles, motes, running lights, bursts; `light(on)` |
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
| `src/client/Struck.luau` | A line of text that starts with a crossed-out price |
| `src/client/Rich.luau` | Colored words in a sentence |
| `art/shop/` | Draws the pictures |
