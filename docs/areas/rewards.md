# Rewards

The REWARDS window: eleven timed rewards for a day of play, what Roblox Plus members get, and what friends are worth. Also DAILY CHESTS, the seven for coming back, and HEADING OUT?, the free gift offered when Roblox's menu is opened.

**Read:** [ui](../reference/ui.md) for screens; [economy](economy.md) before changing an amount; [shop](../reference/shop.md) before writing about Roblox Plus prices.

**Check:** `bash tools/test.sh rewards daily stay coop tickets hud badges run`. Then draw it: `ONLY=rewards` with `dump`, and `tools/ui-preview/rewards.luau` for the models and a chest being opened, `tools/ui-preview/daily.luau` for the seven days ([previews](../guides/previews.md)).

## Rules

- Four pages: home, timed, premium, friends. The times are 5, 10, 15, 20, 25, 30, 40, 50, 60, 70 and 80 minutes: coins first, then rarer chests (Nate).
- A chest is on the screen, the player presses it, coins rain and the rest is shown (Nate).
- The page never promises what a player can't get: Roblox Plus shop prices say "When the shop opens" until `Store.Open`.
- Amounts are minutes of income on the newest claw machine (`Economy.price`), paid with `Rules.refund`. They are not earnings, so waiting never finishes a rebirth goal.
- No capsules, fuses or worker tickets in here: those only come from playing.
- The server pays when the chest is pressed, not when the show ends. Closing the window loses nothing.
- The day changes at midnight UTC, but never throws away a reward that waits, and never cuts off a player halfway through the row.
- An invite pays both sides, only for someone who had never played, after 5 minutes, and for 5 friends at most. Roblox [allows this](https://create.roblox.com/docs/production/promotion/referral-system); recheck before changing it.
- DAILY CHESTS (Nate): seven days on one page, up on joining, one press to open, one to skip, day 7 prismatic. One a day (midnight UTC); a missed day only waits, and the row starts again after the seventh. Nobody who has never sold a toy gets the pop-up, only the badge.
- What opens by itself on joining goes through `Arrivals.put`, never `Hud.open`: WELCOME BACK is 1, the chests are 2.
- Days 3, 6 and 7 hold a sure Epic, Legendary and Divine toy (Nate), day 7's always with a trait. `Daily.toys` works them out from the player and the row, so the page shows the very toy that comes: on those cards and in the opening the toy and its rarity come before the coins. With a full line it is owed (`dailyToys`) and comes later.
- One press is all a daily chest needs (Nate: fast, smooth, little input): `LootReveal`'s `brisk`, `star` and `away` halve the times, bring the toy out first and end the scene by itself. From the press to the game takes about 4.5 s, day 7 about 6 s; a press at any time skips ahead.
- A Divine toy is never too tough (`Pool.ease`: 15 to 30 hammer hits on any machine), but it pays about 194,000 coins with an average trait: 10 minutes of play on the Epic machine, over an hour below it.
- HEADING OUT? (Nate): an instant smash of the pad toy or a free toy. Kept friendly: free, one press shuts it, no countdown, no guilt, once a visit after 3 minutes, one gift in 20 hours (saved as `stayGift`). The server decides.

## Lessons

- For a page that must not stutter: warm its models ahead (`DailyWindow.warm`), hide it under a full-screen scene, remake only the cards that changed, and let at most one ViewportFrame move its camera.
- A game cannot draw over Roblox's menu, close it or see who is leaving: only `GuiService.MenuOpened` and `MenuClosed`. So the offer is built as the menu opens and plays its entrance again as it shuts.
- Give `LootReveal` a `rarity` and it goes off in that rarity's way ([particles](../reference/particles.md#a-raritys-reveal)); without one it is a plain burst. Coins and bursts fly behind the thing, words, cards and buttons (Nate).
- `LootReveal` is shared with purchases ([shop](../reference/shop.md#the-reveal)): after a change film a chest and a purchase, on a phone too, and run `tests/reveal` and `tests/rewards`.
- A `StatRow` given a `ZIndex` paints its frame over its own words. Put the `ZIndex` on a frame around it.
- Membership is `Checkout.isMember`: Roblox Plus, or the older Premium. Never ask for only one of the two.
- Studio's light washes out white and pale faces that the preview shows fine. Keep model colors below full white and the ViewportFrame's `Ambient` near 138.
- A lid stands open for longer than it is shut: model its inside.

## Gaps

- "More to come" for members has nothing behind it yet.
- An invite can only be tried on the live game: Studio has no `ReferredByPlayerId`.

## Files

| File | Job |
|---|---|
| `src/shared/Rewards.luau` | Pure: the row, what is inside each, the day, the friend numbers |
| `src/shared/Models/RewardModels.luau` | The eleven models, with hinge, lid and what is inside |
| `src/server/Features/Rewards.luau` | Counts time, pays rewards and invites |
| `src/server/Friends.luau` | Who is friends with whom on this server, and the sales bonus |
| `src/shared/Daily.luau` | Pure: the seven days, what is in each, one a day |
| `src/client/DailyWindow.luau` | DAILY CHESTS, and opening one |
| `src/client/PrismShow.luau` | Day 7's opening: seven gems, beams, waves, shards |
| `src/client/Messages/Daily.luau` | Brings the window up on joining; what was opened |
| `src/client/Arrivals.luau` | One line for everything that opens by itself on joining |
| `src/client/RewardsWindow.luau` | The window and its four pages |
| `src/client/RewardParts.luau` | Its cards, prizes and rows, and how a reward is written |
| `src/client/RewardStage.luau` | A model in a ViewportFrame, with a lid that opens |
| `src/client/LootReveal.luau` | The full-screen reveal: chests here, Robux purchases in `PurchaseReveal.luau` |
| `src/client/Invite.luau` | Roblox's invite window |
| `src/client/Messages/Rewards.luau` | Server message: a reward was opened |
| `src/shared/Stay.luau` | Pure: who is due a leaving offer |
| `src/server/Features/Stay.luau` | Picks what can be given, and gives it |
| `src/client/StayWindow.luau` | HEADING OUT? |
| `src/client/Messages/Stay.luau` | Asks when the menu opens; opens the offer and the rolled toy's reveal |
