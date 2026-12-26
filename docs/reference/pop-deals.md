# Deals that pop up

A small card slides in while playing, stays 15 seconds and leaves; on a computer its bar runs out for the card, not the offer, so it says Also in SHOP (a phone shows neither). Both sizes carry the item's name like a shop card: `DealCard.band` and `DealCard.title`, the loudest words there. At a machine whose upgrade card is open it steps aside, keeps its time and comes back after. A press opens the deal on the whole screen; BUY on either goes to Roblox's window. The first that fits, from `PopupDeals.luau`:

| Moment | Deal |
|---|---|
| Second sale of a new player, after a claw win | First Smash Kit |
| Toy needs 40 or more hits, Uncommon machine or better, no nuke held | One Mini Nuke |
| An earned Frenzy just ended | Frenzy Now |
| Third full bag this visit | Fizz Sip |
| 10 sales this visit, Rare machine or better | Double Coins |
| 10 minutes in | Warm-Up Toast |
| 20 minutes in, Uncommon machine or better | A hot deal of the week, 199 Robux at most |

A new player is offered nothing before their second sale, short on coins and away from the claw included (`PopupDeals.early`). No card slides in while their first upgrade is being shown.

Limits: 5 minutes apart, 4 a visit; a deal turned down, left alone or bought rests 30 minutes. They wait for a quiet screen, and never offer what can't be bought or holds an owned tool.

**Sell Instantly:** when a player's ten free walk-up sales are gone, its pass comes on the whole screen, once ever (`data.offered`), and never as a small card. It waits for a quiet screen, and for the pass to be on sale.

**Short on coins:** every "You still need" notice (`kind = "broke"`) first asks `Hud.onShort`. The whole screen opens with the cheapest coin pack that covers what is missing, 199 Robux at most, and names the free way. Every 2 minutes at most; otherwise the notice shows as before. A notice about coins that must be earned sets `earn = true`.
