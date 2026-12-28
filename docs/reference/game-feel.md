# Game feel

Targets for smashing and feedback. The numbers come from the [Orvale handoff](../sources/orvale-handoff.md): another game, not playtested by outsiders, so they are starting points. "Today" was read from the code on 2026-12-22 and not seen in Studio. Distances there are in blocks (knee to hip), so convert by eye.

| Area | Target | Today |
|---|---|---|
| Hit freeze | 30 ms, +30 critical, +40 last hit, 90 cap | Per weapon: hammer 70 ms, bat 85, fists 45, nunchucks 25 (`freeze` in `src/shared/Attacks/`), +35 on a combo's last strike, 90 on the hit that finishes a toy |
| Sound variety | Pitch ±4%, volume down to 92%, never the same clip twice running | Each moment has its own [sound](sounds.md); random pitch on hits |
| Sound limits | 32 at once, 2 of one sound, 0.03 s between breaks, drop if 0.15 s late | By kind in `SoundMix.luau`: 4 blows, 3 small ones, 2 of one sound |
| Pickup chime | Steps up (3 times at most) while pickups are within 0.9 s | Climbs a scale for 14 pickups while they are within 0.9 s (`Config.Debris.Streak`) |
| Pickup streak | One icon counts up and grows; after 1 s quiet, waits 0.28 s, bursts up to 64 icons that fly 0.5 to 0.7 s to the bag; 4 lines at most | Built: every piece flies to the chest, "+N" space and coins count up by the bag meter, then slide into it after 0.9 s |
| Popups | In 0.38 s, hold 3 s + 1.1 s per line (8 s cap), out 0.34 s; repeats become x2; 3 on screen; wait while a menu is open | Built: `Popups.luau`, timings in `Config.Popups` |
| Big reward card | Wind-up 0.30 s, unfold 0.34 s, title 0.5 s, rows 0.22 s apart, holds 4.2 s + 0.7 s per row (8 s cap), no click | A marquee sign, sized by the win |

## Rules

- Every outcome has a sound and a visual, failures included. "Too tough for this hammer" needs a dull knock and a reason.
- Show damage before a break (cracks or lost parts).
- Rarity reads the same everywhere: color, glow, name.
- One particle system, one set of timings, one helper each for popups, buttons and number formatting.
- A new effect must not slow loading or frames. Compare the slowest 1% of frames before and after (about 5% is noise). If it is slower, ship it switched off.

## Priority

1. Real hit sounds with variation and limits.
2. Judge the hit freeze, kick and layered sounds in Studio.

## Finishing blow

- The finishing blow is screen only (client/FinalSmash): slow motion (client/SlowMo), two cuts, lit drops. The whole scene only for a first smash, Rare+ or Huge/Colossal, never a Keeper (`FinalSmash.worth`); the rest get a 0.35 s catch that holds nothing up. Anything new that moves by the clock near the toy should read `SlowMo.rate()`.
- Signs have `CanQuery` off, so no ray or bounds query finds them: the finishing shot tests the parts round the pad itself, picks its two places clear of them, and cuts there and back without travelling.
