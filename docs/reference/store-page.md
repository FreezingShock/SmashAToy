# Roblox game page

The files Nate uploads by hand are in `art/store/`: `icon-1024.png`, `icon-512.png`, `thumbnail-1920x1080.png`, `description.txt`.

- **Genre:** Simulation, Incremental Simulator (proposed). Runner-up: Tycoon. The form locks a choice for 3 months.
- **Limits on the form (2026-12-22):** jpeg, png or bmp under 3 MB; icon 1:1, thumbnail 16:9; description 1,000 characters. Emoji can count as more than one, so the text stays under 1,000 bytes too.
- **Rules:** show only what players will find. No hashtags or control lists in the description. Keep the thumbnail's bottom edge clear, the player count covers it. Sources: [icons](https://create.roblox.com/docs/production/publishing/experience-icons), [thumbnails](https://create.roblox.com/docs/production/publishing/thumbnails), [descriptions](https://create.roblox.com/docs/production/publishing/descriptions), [genres](https://create.roblox.com/docs/production/publishing/experience-genres).

## Rendering again

```
lune run tools/dump_models /tmp/models.json
python art/source/store.py icon /tmp/models.json art/store
python art/source/store.py thumb /tmp/models.json art/store 1 48
```

For a draft in seconds, end with `0.5 12` (scale, samples). The thumbnail takes about 4 minutes at full size.

Check the icon at 48 pixels. A smashed toy needs both eyes intact to read as a toy: pass their colors as `keep`. A black hat or a broken face turns to mush at that size.

When toys, tools or bags are added, update the counts in `description.txt`.

## The studio's Roblox community

`python art/source/community.py <out dir>` draws the emblem (1024 and 512 square) and the 1440x456 cover for FreezingNexus, the name Nate picked, plus a 2048x1152 YouTube banner whose name, tagline and emblem sit in the middle 1235x338 that every screen shows ([YouTube help](https://support.google.com/youtube/answer/10456525)). Roblox takes a cover only at 1440x456 or 720x228, the name up to 50 characters and the description up to 1,000. Creating a community costs 100 Robux ([help page](https://en.help.roblox.com/hc/en-us/articles/203313730-How-to-create-a-Community)); Nate does that by hand. The final renders and the description are in the project folder shared between threads.
