# Robux shop

What it sells, the rules it follows, and how to put something on sale. Catalog: `src/shared/Store.luau`. Roblox ids: `src/shared/StoreIds.luau`. Looks: [shop-art](shop-art.md).

Nothing is on sale yet (`Store.Open` is false). The window says OPENING SOON, and an item with id 0 shows COMING SOON and cannot be bought. In a Studio play test, finished items with id 0 can be "bought" for free to try them.

## The page

One page that scrolls (Nate, 2026-12-22). The drawers on the left jump to a section and follow the scrolling.

| Section | What | Rule |
|---|---|---|
| Quick buys | Ten items from 4 to 49 Robux (Nate, 2026-12-23) | First on the page; a pack costs less than its parts, which are sold beside it all year |
| Growth strip | How much deals have grown for this player | Updated in place |
| Deals | Two hot deals a week | They change Monday 15:00 UTC; each returns after three weeks away |
| First time | First-time deals, the member banner | One per player, no timer, never a gift |
| Bundles | Tools, coins and boosts together | "Separately" only when every part really is sold alone |
| Passes | Bought once | `soon = true` until the feature exists |
| Boosts | Timed perks | Time runs only while playing |
| Coins | Coin packs | The first purchase of each pack is doubled |

A card's green price goes straight to Roblox's own window (Nate, 2026-12-22). The little cart, or anywhere else on the card, opens the item's page: everything inside, the price, FOR ME or FOR A FRIEND, ADD TO CART and BUY NOW. The little cart shows a check once the item is in the cart.

**Deals grow.** `Store.scale(earned)` multiplies the coins in packs, bundles and deals, x1 to x100, by the coins the player ever earned (`data.earned`: sales, workers, book rewards; never bought coins). The Robux price stays the same. The server works it out when it gives the goods, and it can only go up, so nobody gets less than the card showed. Steps are `Store.Scales`, how much each takes is `Store.earnedFor`. x2 is at 16,000 earned, x10 at 240,000, x100 at 11 million.

What coins buy is a separate menu, UPGRADES (Nate, 2026-12-22): weapons, gear and workers in `src/client/Upgrades.luau`. Tiles on the left, the chosen thing on a podium (`UpgradeStage.luau`), its next level and price on the right. A level sends a wave of voxels over it; a tier takes it apart, spells the tier and rebuilds it. Both are the shared `Morph` animation (the effects card). The screen compares each state from the server with the last one to know what to play. Add a section to `Upgrades.Sections`; a new weapon needs nothing here, a new bag needs a shape in `src/shared/Models/BagModels.luau`, new gear needs a model in `src/shared/Models/GearModels.luau` and a line in `GearInfo.List` and `GEAR_ROWS`, a style in `MorphStyles` and a place in the Arcade (`gear` in `MapLayout.json`). Neither menu links to the other. The counters, the upgrades sign, the characters and the book all open UPGRADES.

### Gear in the Arcade

The six gear upgrades also stand in every Arcade (Nate): all on the door wall, the bag, the claw and a workbench for three left of the door, the buyer deal by the bank.

- Items of kind `gear` in `MapLayout.json` say where, and which gear each table holds. Table designs are in `src/server/GearStands.luau`.
- The server writes one number on a stand, `Level`. Each client near enough builds the gear from `GearInfo` on a `Podium`, exactly as UPGRADES does (`MorphModel`), and plays `Morph` when the number changes.
- Within 45 studs a stand is in the detailed cubes, further off in plain parts.
- Buying at a stand and in the menu both go through `Upgrades.gear` on the server. The prompts are away while a window is open, and a level bought in the menu plays on the stand once the window shuts.
- E buys one level, F every level the coins reach (`Rules.reach`, "all").

## How a purchase works

1. The client sends `buyRobux` with an item id. `src/server/Checkout.luau` checks `Store.status` and opens Roblox's own window.
2. Products are given in `ProcessReceipt`, never in a "prompt finished" event. The receipt id is saved with the goods, and Roblox hears PurchaseGranted only after the save worked.
3. Passes are given only when `UserOwnsGamePassAsync` says so, on joining and after a purchase.
4. An owned tool in a bundle turns into Double Fizz time. The card says so before paying.

**The cart** holds up to 8 things, one of each, until the player leaves. Roblox sells one pass or product per window ([PromptBulkPurchase](https://create.roblox.com/docs/en-us/reference/engine/classes/MarketplaceService#PromptBulkPurchase) is for avatar items only), so `Checkout.cart` opens the windows one after another. Closing one stops there: what was paid is theirs, the rest stays in the cart.

**A gift** needs its own developer product (`StoreIds.gifts`): a pass can't be bought for someone else, and a receipt does not say who a product is for. So `Checkout.gift`:

1. checks that the friend is on the server, does not own the pass and may have the item (`Store.canReceive`),
2. writes who it is for in the buyer's save (`data.gifting`) and opens Roblox's window,
3. when the receipt comes, leaves a message in the friend's save (`Save.mail`). They get it at once, or when they next join. The message carries the receipt id, so it is given once.

The contents are worked out for the friend: their tools, their growth, no doubled first pack. A gifted pass is kept in `data.gifted`. A pass they came to own meanwhile turns into Double Fizz worth its price. A receipt with nobody written down goes to the buyer. Gifts cost the normal price, also for members.

### The reveal

`Checkout.celebrate` sends `purchased` with what was really given: `{ id, name, contents, swapped, from, to }`. If Roblox's window is still open it is held until that closes, 6 seconds at most. The goods never wait for any of this.

`PurchaseReveal.luau` queues them and plays each with `LootReveal.luau`, the scene the timed chests use: the picture drops in, opens by itself, and the rewards land in the shop's order. A gift is wrapped and waits for a press. It waits for a machine, a show, a conversation, a frenzy, the bare title screen, an open chest and a cart being paid; a gift also waits for a pause in the smashing.

A press opens it, the next lands everything, the next ends it; with one thing inside, one press less. Cards come from `DealCard.benefit` and `ShopItem.perks`, so a new kind of content only needs those. A content with `charge` adds USE NOW, which sends `useCharge`. Something that was not bought joins the queue with `PurchaseReveal.put(function(compact) return show end)`, a `LootReveal.Show`.

**Charges** are used once, when the player likes: Mini Nuke, Frenzy Now, Confetti Pop (`Store.Charges`). A purchase adds to `data.charges`; a button beside the boost rings (`Boosts.luau`) sends `useCharge`, and `src/server/Features/Charges.luau` decides.

- A Mini Nuke takes the whole toy on the player's own pad, for the same parts and Core as smashing it. Not the very first toy. It is spent when it lands, so nothing is lost if the toy is gone by then.
- A bought Frenzy runs `Store.FrenzySeconds` (15; an earned one starts at 6). It gives no Toy Cannon fuse, because a fuse wins a random toy.
- Charges can't be gifts, and a rebirth keeps them.

**The First Smash Kit card** comes once, after the first sale ever, when the screen is quiet (`Hud.firstDeal`). It has no timer on it, closes with X and leaves by itself after a minute. The kit stays in SHOP.

Perks are added up in `Store.perk`: `sell`, `power`, `recharge`, `reach`, `sign`, and two that only change looks: `confetti` (`Coop.finish`) and `rainbow` (`Room.paintSign` marks the machine). New payments must use `Sales.saleBonus(session)` in `src/server/Sales.luau`, not `toyBonus`.

## Roblox rules (checked 2026-12-22, check again before selling)

- **Coins count as a paid random item**, because claw plays cost coins and give a random toy ([rules](https://create.roblox.com/docs/en-us/production/monetization/paid-random-items)). Before a play costs coins, every outcome must be shown with its percentage, adding up to 100%. Players with `ArePaidRandomItemsRestricted` must not get them; the shop hides everything with coins for them. Nothing sells while `Store.Open` is false: Nate chose to open the whole shop at once.
- Double Coins and Double Fizz raise coins earned by playing. The rules do not name that case. Showing the full odds first settles it either way.
- **Deals must be real** ([rules](https://en.help.roblox.com/hc/en-us/articles/47965051378324-Presenting-Experience-Items-and-Subscriptions)): no timer that restarts for the same offer, no made-up "before" price, and say how long it lasts. Every hot deal's items sell at their normal price all year.
- **Member price.** [Roblox Plus](https://create.roblox.com/docs/en-us/production/monetization/roblox-plus) replaced new Premium sign-ups in 2026. Roblox itself takes 10 to 20% off passes and products for Plus members. Our member price on cheap items comes on top: a product has one price, so each needs a second, cheaper product, listed under `members`. Passes cannot have one.
- Gifts are not named in the paid random item rules. We treat a gift as a purchase by the one who gets it: a player who must not get paid random items can neither buy nor be given anything with coins.
- Prices on screen come from Roblox (`GetProductInfoAsync`), since they differ per player. The prices in `Store.luau` are only the plan.
- Keep first-time deals, hot deals, gifts and member products **unlisted**: a [listed product](https://create.roblox.com/docs/en-us/production/monetization/developer-products) can be bought outside the game, past these checks.

## Adding an item

1. Add it to `Store.luau`, and its id with 0 to `StoreIds.luau` (also under `members` if it has a member price, and under `gifts` unless `Store.giftable` says no).
2. Draw it: a scene in `art/shop/deals.py`, then `python3 art/shop/build.py`.
3. Run `lune run tests/shop` and `tests/gifts`. They fail on a missing picture, id, icon or a fake saving.

To finish a coming soon pass: build the feature, give it a `perk` (or read `session.passes`), remove `soon`.

## Before it opens

Checked against [Roblox's odds rules](https://create.roblox.com/docs/en-us/production/monetization/paid-random-items) on 2026-12-22.

| Must be true | State |
|---|---|
| Every toy, trait and size has its percentage on show before a play is paid for | Built: PRIZES, ODDS button (`src/shared/Odds.luau`). Not seen in Studio |
| Every way to pay for a play goes through that screen | Yes |
| Rounded chances keep four more decimals than their first digit that is not zero (1.6667%, not 1.667%), and a line says they are rounded | Built: use `Odds.text()` and `Odds.Note` for any other chance shown |
| Anything else random that changes a toy's worth, such as gold cards, has its own chances listed | Waits for that feature |
| Lucky Fizz and Lucky Star: the odds list shows the raised chances while they are active | Both stay `soon` until `Odds.traits()` and `Odds.sizes()` do |
| A test purchase works in Studio | Not done |

## Going on sale

The steps, prices and descriptions: [shop-launch](shop-launch.md). Nate decides it.
