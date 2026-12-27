# Tooltips

One system for the whole game. A thing gets a tooltip with one call when it is made:

```lua
Tooltip.attach(button, function()
	return Tips.core("Mythic") -- asked again five times a second while it is up; nil shows nothing
end, { side = "left", tap = true })
```

- **What it holds** is a `Tip` (`TooltipCard.luau`): title, small words over it, an icon or a toy, a count, labels, a sentence, a bar, rows, lines, a hint. Everything but the title may be left out.
- **Color:** `rarity`, or a `color`, or a `face`. `glow` (1 to 7, a rarity's own place by default) makes it livelier: 3 glints, 4 sparkles, 6 has lights running round the header.
- **Pictures in a line:** `"{coin} 1,250"` draws the icon of that name. Works in row values, lines and hints.
- **Rows** are `StatRow.luau`, which UPGRADES and ITEMS draw their own rows with too. Change the look of a row there and it changes everywhere. Sizes follow from the row's height. A row's frame takes the color of its value when that is set (Epic, green for ready), else its icon's from `Theme.IconHues`: give a new icon a color there. Long values shrink clear of their name.
- **Opening:** a mouse rests 0.2 s, then the next ones open at once; a click puts it away. A gamepad's selection opens it. A finger holds for 0.4 s, and letting go then does not press. `tap = true` is only for things that are not buttons: it opens when the finger lifts, so a swipe that starts there scrolls, and stays 6 s to be read.
- **Closing:** also when a list scrolls its thing out of sight, or out from under a mouse that lies still, which Roblox does not report. Every window gets this by itself.
- **Side:** the wanted one if the card fits, else the first that has room; the pointer stays on the target.
- Words that more than one screen uses go in `Tips.luau`; a window with its own list (UPGRADES, ITEMS, BOOK) makes its tips from that list.
