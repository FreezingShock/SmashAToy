# Sky

The day and night cycle: sixteen pictures of Nate's Orvale sky that fade into each other, the sun and moon, one clock for everyone, and the small lean of the winter light with the hour.

**Read:** the light's own numbers are the [map](map.md) card's; pictures go up as in [uploading](../guides/uploading.md).

**Check:** `bash tools/test.sh day_sky map sunlight devkit`.

## Rules

- `DaySky.enabled` is the one switch. Off is the still sky of `LightLooks` and the old glass. It also stays the old sky until every picture has an id.
- Nate likes the winter light (2026-12-26): its direction, `ClockTime` and paint stay. Only the numbers of `DaySky.light` lean with the hour, and `DaySky.Shift = 0` takes them off. A night `ClockTime` would also dim the real sky to black.
- Nothing jumps. The front cube takes other pictures only while it is clear, the back one only while the front hides it, and neither is shown before all six are loaded (`turn` in `DayNight`). Any change of the clock goes through the same steps.
- The real Sky shows in Glass parts and on metal. It takes the cubes' picture once they hide it (`follow`); until the first pictures are in, and after a failure, it is the look's dusk sky.
- `sky_day.py` bends the pictures against Roblox's tone curve and the grade of `bluehour`. Change that grade and the sky shifts with it: measure the `test` faces again and run it anew.
- A picture that fails is asked for again every 4 s.
- Nothing over an opening to the sky may be `Glass`: Roblox hides see-through things behind it, and pictures on parts are. The skylights are clear `SmoothPlastic`.
- The cubes hide where another place has a sky of its own: the prize chamber and the space room.
- Phones and slow devices use the eight main times.
- New pictures: `python -I art/source/sky_day.py <unpacked pack>`, upload, `ids.py apply`. The moon is always opposite the sun; the pack's own moon jumps at midnight.

## In Studio

Server `Kit.run`: `{ "sky", 19 }` holds seven in the evening, `{ "sky", { hour = 5, speed = 12 } }` runs a day in two minutes, `{ "sky", false }` is the real clock. Client: `{ "sky" }` says what is up, `{ "sky", { back = "test", front = "test", alpha = 0.5 } }` shows the named test faces, `{ "sky", { cubes = false } }` takes the cubes away so the real Sky shows, `{ "sky", false }` ends that.

## Files

| File | Job |
|---|---|
| `src/shared/DaySky.luau` | Pure: times, clock, sun, faces, light |
| `src/shared/DaySkyIds.luau` | The pictures' ids |
| `src/client/DayNight.luau` | The two cubes, sun and moon |
| `art/source/sky_day.py` | Makes `art/sky/day/` from the pack |
| `tests/day_sky.luau` | Clock, fades, late pictures, light |
