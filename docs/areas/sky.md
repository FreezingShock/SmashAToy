# Sky

The day and night cycle: sixteen pictures of Nate's Orvale sky that fade into each other, the sun and moon, one clock for everyone, and the small lean of the winter light with the hour.

**Read:** the light's own numbers are the [map](map.md) card's; pictures go up as in [uploading](../guides/uploading.md).

**Check:** `bash tools/test.sh day_sky sky_preview map sunlight devkit`.

## Rules

- `DaySky.enabled` is the one switch. Off is the still sky of `LightLooks` and the old glass. It also stays the old sky until every picture has an id.
- Nate likes the winter light (2026-12-26): its direction, `ClockTime` and paint stay. Only the numbers of `DaySky.light` lean with the hour, and `DaySky.Shift = 0` takes them off. A night `ClockTime` would also dim the real sky to black.
- The sun is Roblox's own (Nate, 2026-12-26: "make sure the roblox sun is taken priority"): its picture, drawn at `GetSunDirection()`, with `ArcadeRays` round it. It stands still by day and fades out before dusk, because moving it means moving `ClockTime`, and with it every shadow, sun shaft and the light's strength.
- The cubes cover the engine's sun, and a part sorted between them gets cut by a face at some camera angles. So the sun and moon are pictures on the faces of the front cube (`DaySky.onFace`), one `ZOffset` higher. Both stay on the top face: on an edge between two a line shows through them, bright where the faces overlap and dark where they only touch (Studio, 2026-12-26).
- Roblox loads only pictures that are drawn: a face nobody has looked at never gets `IsLoaded`. The `DaySkyPictures` pixels on the player's screen load all six and say when they are there.
- Nothing jumps. The front cube takes other pictures only while it is clear, the back one only while the front hides it, and neither is shown before all six are loaded (`turn` in `DayNight`). Any change of the clock goes through the same steps.
- The real Sky shows in Glass parts and on metal. It takes the cubes' picture once they hide it (`follow`); until the first pictures are in, and after a failure, it is the look's dusk sky.
- `sky_day.py` bends the pictures against Roblox's tone curve and the grade of `bluehour`. Change that grade and the sky shifts with it: measure the `test` faces again and run it anew.
- Roblox shows white at about 220 of 255 at most, so the day looked pale. Five times (`bright` in `DaySky`) have a second set, `<time>_bright_<face>`, made for a `SurfaceGui.Brightness` of `DaySky.Gain`; the plain set stays for the real Sky, and stands in until the bright one has ids. More than 2 passes the look's bloom threshold.
- A picture that fails is asked for again every 4 s.
- Nothing over an opening to the sky may be `Glass`: Roblox hides see-through things behind it, and pictures on parts are. The skylights are clear `SmoothPlastic`.
- The cubes hide where another place has a sky of its own: the prize chamber and the space room.
- A `Sky` has Lf at +X and Rt at -X, and draws Up a quarter turn round: hence the `<time>_up` pictures. Until those have ids the top of reflections is turned.
- Phones, and devices slow for 20 s without a break, use the eight main times.
- New pictures: `python -I art/source/sky_day.py <unpacked pack>`, upload, `ids.py apply`. The moon has a path of its own (`DaySky.moon`): the pack's jumps at midnight.

## In Studio

Without Play: the Day sky button, from the plugin in `tools/studio-preview/SkyPreview.server.lua` ([install](../guides/studio.md)). It runs the same `DayNight`, with stand-ins for what would change the place, so a new `require` or service there needs one in the plugin too.

Server `Kit.run`: `{ "sky", 19 }` holds seven in the evening, `{ "sky", { hour = 5, speed = 12 } }` runs a day in two minutes, `{ "sky", false }` is the real clock. Client: `{ "sky" }` says what is up, `{ "sky", { back = "test", front = "test", alpha = 0.5 } }` shows the named test faces, `{ "sky", { cubes = false } }` takes the cubes away so the real Sky shows, `{ "sky", false }` ends that.

## Files

| File | Job |
|---|---|
| `src/shared/DaySky.luau` | Pure: times, clock, sun, faces, light |
| `src/shared/DaySkyIds.luau` | The pictures' ids |
| `src/client/DayNight.luau` | The two cubes, the sun and moon on them |
| `art/source/sky_day.py` | Makes `art/sky/day/` from the pack |
| `tools/studio-preview/SkyPreview.server.lua`, `tools/studio-preview/sky.project.json` | Plugin: the sky in Studio's edit view |
| `tests/sky_preview.luau` | The plugin adds and removes only its own |
| `tests/day_sky.luau` | Clock, fades, late pictures, light |
