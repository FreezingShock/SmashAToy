# The violet dusk sky comes up by itself
- Area: map
- Needs: desktop
- Do: a fresh Play, wait a minute, read `Lighting:GetAttribute("OwnSky")` on the client, picture straight up through the glass roof
- Look for: true, violet with pink bars of cloud, no seams, never black. Most likely wrong: false with the usual clouds, which means `PreloadAsync({ sky }, callback)` in `hangSky` (client `Atmosphere`) did not report all six faces; print each id and status it gives
