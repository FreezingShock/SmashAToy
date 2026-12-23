# Roblox game page

The files Nate uploads by hand are in `art/store/`: `icon-1024.png`, `icon-512.png`, `thumbnail-1920x1080.png`, `description.txt`.

- **Genre:** Simulation, Incremental Simulator (proposed). Runner-up: Tycoon. The form locks a choice for 3 months.
- **Limits on the form (2026-12-22):** jpeg, png or bmp under 3 MB; icon 1:1, thumbnail 16:9; description 1,000 characters. Emoji can count as more than one, so the text stays under 1,000 bytes too.
- **Rules:** show only what players will find. No hashtags or control lists in the description. Keep the thumbnail's bottom edge clear, the player count covers it. Sources: [icons](https://create.roblox.com/docs/production/publishing/experience-icons), [thumbnails](https://create.roblox.com/docs/production/publishing/thumbnails), [descriptions](https://create.roblox.com/docs/production/publishing/descriptions), [genres](https://create.roblox.com/docs/production/publishing/experience-genres).

Testing concepts and the workflow (what to test, how to read it) are in the project's shared folder, `marketing/thumbnails/`. Icons must show no violent contact, per the icons page. Render the concepts with `tools/store_paint.luau` then `art/source/store_concepts.py`.

## Rendering again

```
lune run tools/dump_models /tmp/models.json
python art/source/store.py icon /tmp/models.json art/store
python art/source/store.py thumb /tmp/models.json art/store 1 48
```

For a draft in seconds, end with `0.5 12` (scale, samples). The thumbnail takes about 4 minutes at full size.

Check the icon at 48 pixels. A smashed toy needs both eyes intact to read as a toy: pass their colors as `keep`. A black hat or a broken face turns to mush at that size.

When toys, tools or bags are added, update the counts in `description.txt`.
