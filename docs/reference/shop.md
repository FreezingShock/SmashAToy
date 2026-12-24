# Robux shop

What it sells, the rules it follows, and how to put something on sale. Catalog: `src/shared/Store.luau`. Roblox ids: `src/shared/StoreIds.luau`. Looks: [shop-art](shop-art.md).

`Store.Open` turns all sales on or off. Off, the window says OPENING SOON and nothing can be bought. On, a finished item whose id is still 0 is left out (`hidden`), and one marked `soon` says COMING SOON. A pass Roblox has off sale is left out too (`Prices.sold`). In a Studio play test, finished items with id 0 can be "bought" for free to try them; one with an id opens Roblox's own window, which charges nothing in Studio.

## The page

One page that scrolls (Nate, 2026-12-22). The drawers on the left jump to a section and follow the scrolling.

| Section | What | Rule |
|---|---|---|
| Quick buys | Ten items from 4 to 49 Robux (Nate, 2026-12-23) | First on the page; a pack costs less than its parts, which are sold beside it all year |
| Growth strip | How much deals have grown for this player | Updated in place |
| Deals | Two hot deals a week | They change Monday 15:00 UTC; each returns after three weeks away |
| First time | First-time deals, the Roblox Plus banner | One per player, no timer, never a gift |
| Bundles | Tools, coins and boosts together | "Separately" only when every part really is sold alone |
| Passes | Bought once | `soon = true` until the feature exists |
| Boosts | Timed perks | Time runs only while playing |
| Coins | Coin packs | The first purchase of each pack is doubled |

A card's green price goes straight to Roblox's own window (Nate, 2026-12-22). The little cart, or anywhere else on the card, opens the item's page: everything inside, the price, FOR ME or FOR A FRIEND, ADD TO CART and BUY NOW. The little cart shows a check once the item is in the cart.

**Deals grow.** `Store.scale(earned)` multiplies the coins in packs, bundles and deals, x1 to x1,000, by the coins the player ever earned (`data.earned`: sales, workers, book rewards; never bought coins). The Robux price stays the same. The server works it out when it gives the goods, and it can only go up. Steps: `Store.Scales`, `Store.earnedFor`. x2 is at 1,400 earned, x10 at 14,000, x100 at 360,000, x1,000 at 9.7 million, so 25 Robux buys about 1 to 3 minutes of play on every machine (`design/pack_minutes.py`).

What coins buy is a separate menu: [upgrades window](upgrades-window.md).

## How a purchase works

1. The client sends `buyRobux` with an item id. `src/server/Checkout.luau` checks `Store.status` and opens Roblox's own window.
2. Products are given in `ProcessReceipt`, never in a "prompt finished" event. The receipt id is saved with the goods, and Roblox hears PurchaseGranted only after the save worked.
3. Passes are given only when `GetPassOwnershipAsync` says so, on joining and after a purchase. A Roblox [free trial](https://create.roblox.com/docs/production/monetization/passes#free-trials) works like the pass but sits in `session.trials`: still for sale, never saved, and asked about every 30 seconds, since Roblox doesn't say when it ends.
4. An owned tool in a bundle turns into Double Fizz time; the card says so first.

**The cart** holds up to 8 things, one of each, until the player leaves. Roblox sells one pass or product per window ([bulk purchase](https://create.roblox.com/docs/en-us/reference/engine/classes/MarketplaceService#PromptBulkPurchase) is avatar items only), so `Checkout.cart` opens the windows one after another. Closing one stops there and keeps the rest in the cart.

**Gifts are parked** (Nate, 2026-12-23): `Store.Gifting` is false, so no gift button shows and the server refuses one. `tests/gifts` turns it on to keep the code working. To bring them back, make the products, put their ids in `StoreIds.gifts` and set it to true.

**A gift** needs its own developer product (`StoreIds.gifts`): a pass can't be bought for someone else, and a receipt does not say who a product is for. So `Checkout.gift`:

1. checks that the friend is on the server, does not own the pass and may have the item (`Store.canReceive`),
2. writes who it is for in the buyer's save (`data.gifting`) and opens Roblox's window,
3. when the receipt comes, leaves a message in the friend's save (`Save.mail`). It arrives at once or on their next join, once only (it carries the receipt id).

Contents fit the friend: their tools and growth, no doubled first pack. A gifted pass is kept in `data.gifted`. A pass they came to own meanwhile turns into Double Fizz worth its price. A receipt with nobody written down goes to the buyer. Gifts cost the normal price, also for members.

### The reveal

`Checkout.celebrate` sends `purchased` with what was really given: `{ id, name, contents, swapped, from, to }`. If Roblox's window is still open it is held until that closes, 6 seconds at most. The goods never wait.

`PurchaseReveal.luau` queues them and plays each with `LootReveal.luau`, the scene the timed chests use: the picture drops in, opens by itself, and the rewards land in the shop's order. A gift is wrapped and waits for a press. It waits out machines, shows, talk, frenzy, the title screen, chests and cart payments.

A press opens, the next lands everything, the next ends (one less with one thing inside). Cards come from `DealCard.benefit` and `ShopItem.perks`, so a new kind of content only needs those. A content with `charge` adds USE NOW, which sends `useCharge`. Unbought things join with `PurchaseReveal.put(function(compact) return show end)`, a `LootReveal.Show`.

**Charges** are used once, when the player likes: Mini Nuke, Frenzy Now, Confetti Pop (`Store.Charges`). A purchase adds to `data.charges`; the button by the boost rings (`Boosts.luau`) sends `useCharge` to `src/server/Features/Charges.luau`.

- A Mini Nuke takes the whole toy on your pad for the usual parts and Core. Not the very first toy. It is spent only when it lands.
- One Mini Nuke purchase is three uses (Nate).
- A bought Frenzy runs `Store.FrenzySeconds`: two minutes (Nate; an earned one starts at 6 seconds), and its parts pay `Store.FrenzyValue` more. Buying it gives no Toy Cannon fuse, because a fuse wins a random toy. The smash meter goes on filling meanwhile: a full one gives its fuse and adds its seconds. Leaving the game ends it.
- Charges can't be gifts, and a rebirth keeps them.

Deals also pop up while playing: [pop-deals](pop-deals.md).

`Store.perk` adds up `sell`, `power`, `recharge`, `reach`, `sign`, and the looks-only `confetti` (`Coop.finish`) and `rainbow` (`Room.paintSign`). New payments must use `Sales.saleBonus(session)` in `src/server/Sales.luau`, not `toyBonus`.

## Roblox rules (paid random items checked again 2026-12-24, the rest 2026-12-22; check again before selling)

- **Coins count as a paid random item**, because claw plays cost coins and give a random toy ([rules](https://create.roblox.com/docs/en-us/production/monetization/paid-random-items)). Before a play costs coins, every outcome must be shown with its percentage, adding up to 100%. Players with `ArePaidRandomItemsRestricted` must not get them; the shop hides everything with coins for them. A change that hides or breaks the odds must turn `Store.Open` off again.
- **The Lucky Potion is one too** ("probability modifier"): it doubles traits on toys put out while it runs, in all three machines, never toys already standing there. Everything that holds it (Boost Buffet, Clover Patch) is hidden from players with `ArePaidRandomItemsRestricted`, like coins (`Store.holdsLuck`). Rarity is not random in this game, so there is no rarity luck.
- Double Coins and Double Fizz raise coins earned by playing. The rules do not name that case; full odds first settles it.
- **Deals must be real** ([rules](https://en.help.roblox.com/hc/en-us/articles/47965051378324-Presenting-Experience-Items-and-Subscriptions)): no timer that restarts for the same offer, no made-up "before" price, and say how long it lasts. Every hot deal's items sell at their normal price all year.
- **Roblox Plus prices** (Nate: no member products of our own). [Roblox takes](https://create.roblox.com/docs/en-us/production/monetization/roblox-plus) 10% off passes and products for Plus members, 20% from their third month, and pays for it. `Prices.luau` asks `GetProductInfoAsync` on the client: `PriceInRobux` is what this player pays, `UserBasePriceInRobux` the price before; `PriceDiscountDetails` names Plus. Never work it out: the older Premium may not get it.
- Gifts are not named in those rules. We treat one as a purchase by the one who gets it: a restricted player can neither buy nor be given anything with coins.
- **Roblox's own shop** sits in its Esc menu and lists every pass on sale. The client hides it while `Store.Open` is false; after that it is where free trials start. Keep its extra button off (Monetization, Shop).
- Keep first-time deals, hot deals, gifts **unlisted**: a [listed product](https://create.roblox.com/docs/en-us/production/monetization/developer-products) can be bought outside the game, past these checks.

## Adding an item

1. Add it to `Store.luau`, and its id with 0 to `StoreIds.luau` (also under `gifts` unless `Store.giftable` says no).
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
| Lucky Potion: its card says the change in numbers, and every ODDS list shows the raised chances while it runs ("dynamically updated when these items are active") | Built (`state.luck`, `Odds.traits(luck)`). Not seen in Studio. Lucky Star stays `soon` |
| The chance to land on the picked toy is on screen before a paid claw play | Being built with "pick a toy" (#390) |
| The [Maturity & Compliance Questionnaire](https://create.roblox.com/docs/production/promotion/content-ratings) says yes to digital purchases and yes to random items in them | Nate, on the Creator Hub, before the build is published |
| A test purchase works in Studio | All seven passes, free in Studio, 2026-12-24. No product bought since the new list, and no real purchase yet: step 6 of [shop-launch](shop-launch.md) |

## Going on sale

The steps, prices and descriptions: [shop-launch](shop-launch.md). Nate decides it.
