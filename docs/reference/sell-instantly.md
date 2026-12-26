# Sell Instantly

Stepping into the green area at your own counter, or at Rusty's cart in the hall, sells the bag with no press (Nate, 2026-12-26), once a visit. Everyone gets ten such sales free, once ever (`data.instantSells`), then it is a 99 Robux pass. Only a walk-up sale that pays counts: E, SELL and workers never do. If Roblox can't say whether a player owns the pass, walking up sells and nothing is counted. Someone else's counter never sells for you. `shared/InstantSell`, `tests/instant_sell`.

The count and the sale change in one step on the server, so no save holds one without the other. A closing server, a machine being played and a filmed shot sell nothing. After any sale the stand waits until the player has stepped 3 studs out of the area.

The area: a green outline, a gold and neon trim and light rising from it, on the floor against the stand (Nate, 2026-12-26). It shows while stepping in sells for this player, and it is exactly where it sells: `InstantSell.Areas` has the size, `client/SellArea` draws it and the server asks `InstantSell.inside`. Change it only there. A sale flashes it. A worker steps into the same spot and sells there, whether or not the outline shows (`SellStand.CashierWait`). Keep people, snow and props out of the cart's: Pip moved aside for it. Pictures: `tools/ui-preview/sell_area`.

The sign over the stand: [a sign that becomes the card](prompts.md#a-sign-that-becomes-the-card). With free sales or the pass it is green and says SELL INSTANTLY!. When they run out the pass is offered once on the whole screen, and the stand goes back to what it was without any of this: the small beacon and Penny's or Rusty's gold card, no sign, no area and nothing green (Nate, 2026-12-26).

The pass is 2133734608. While Roblox has it off sale, an open shop leaves the pass out and nothing offers it; the free sales work all the same.
