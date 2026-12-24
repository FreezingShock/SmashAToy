# Funnels

Creator Hub > Analytics > Funnels shows where players stop. Steps and their names: `src/shared/FunnelSteps.luau`. Sending: `src/server/Funnels.luau`. Roblox's guide: [funnel events](https://create.roblox.com/docs/production/analytics/funnel-events).

| Funnel | Answers | Steps |
|---|---|---|
| Onboarding | Where do new players leave? | Joined, PLAY, hit, first toy broken, parts sold, claw played, second toy broken, first upgrade, Workbench built, Toy Drop built |
| Claw Machine | How high do they upgrade? | Common stages, then each rarity to Divine |
| Weapons | Do they buy weapons? | 2nd, 3, 5, 8, 11 weapons |
| Coins Earned | How far does the economy carry them? | 500 to 10 million |
| Toys Collected | Do they keep collecting? | 1 to 50 toys |
| Time Played | How long do they stay? | 1 minute to 2 hours, all visits added up |
| Drop and Cannon | Do they reach the other machines? | Toy Drop 1 and 10, Cannon built, fired 1 and 10 |
| Workers | Do workers catch on? | Chute, one working, levelled, 2 and 4 working |
| Rebirth | Do they reach the long game? | Divine, ready, rebirth 1, 2, 3, 5 |
| Robux Shop | Where do buyers give up? | Opened, looked at an item, pressed buy, bought |

## Rules

- Roblox takes events only from the published game. The page stays empty until a publish; Studio prints `[Funnel] ...` lines instead.
- Ten funnels is all the page holds. To track something new, replace one.
- Step numbers are the dashboard's key: after publishing, add steps at the end and keep names.
- A player moves down a funnel strictly in order, since Roblox counts skipped steps as done. So a step also means every step above it: someone who never sells stays at "Broke first toy" in Onboarding.
- Onboarding counts only players who were new. The others count everybody, so a player from before the publish fills in their reached steps on their next visit (one step a second).
- The shop funnel counts visits to SHOP. A pop-up deal bought without opening it is not in it. It stays short of "Bought" until sales start.

## In a test

`tests/funnels.luau`; the mock keeps what was sent in `Mock.funnels`.
