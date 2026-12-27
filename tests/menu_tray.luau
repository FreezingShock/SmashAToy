-- The menu tray: its arrow slides it away and back, and the open chat lies over it. lune run tests/menu_tray
local Roblox = require("@lune/roblox")
local Mock = require("./mock")
local _, client, shared = Mock.loadProject(".")
local HudLayout = Mock.require(shared:FindFirstChild("HudLayout"))
local Dock = Mock.require(client:FindFirstChild("Dock"))

local function check(ok: any, what: string)
	if not ok then
		error("FAILED: " .. what, 2)
	end
end

local function buttons(root: any): { any }
	local list = {}
	for _, d in root:GetDescendants() do
		if string.sub(d.Name, 1, 5) == "Side_" then
			table.insert(list, d)
		end
	end
	return list
end

for _, screen in { { 1280, 720, false }, { 1024, 768, true }, { 844, 390, true }, { 568, 320, true } } do
	local at = `{screen[1]}x{screen[2]}`
	local layout = HudLayout.get(screen[1], screen[2], screen[3])
	local page = Mock.Instance.new("Frame")
	local pressed = 0
	local function make(): any
		local dock = Dock.new(page, layout, layout.compact, function()
			pressed += 1
		end)
		dock.show(function()
			return true
		end)
		return dock
	end
	local dock = make()
	local slider, arrow, tray = dock.root.Slider, dock.root:FindFirstChild("MenuArrow", true), dock.root:FindFirstChild("Tray", true)
	check(#buttons(dock.root) == 8 and tray.Visible and not dock.folded(), `{at}: the menu does not start open`)
	check(not screen[3] or math.min(arrow.Size.X.Offset, arrow.Size.Y.Offset) * layout.factor >= 43.9, `{at}: the arrow is too small for a thumb`)

	-- away: the tray ends off the screen and the arrow at its edge
	arrow.Activated:Fire()
	Mock.step(1)
	check(dock.folded() and not tray.Visible, `{at}: the arrow does not put the menu away`)
	local left = layout.dock.left + slider.Position.X.Offset + layout.dock.width + arrow.Position.X.Offset
	check(left >= 0 and left <= 4, `{at}: folded, the arrow is at {left}`)
	dock.badges.book("2")
	check(arrow:FindFirstChild("Badge", true).Visible, `{at}: something new is lost with the menu`)

	-- it stays away when the chat opens and shuts, and when the screen is built again
	dock.cover(nil)
	check(dock.folded(), `{at}: the chat brings the menu back`)
	dock.root:Destroy()
	dock = make()
	slider, arrow, tray = dock.root.Slider, dock.root:FindFirstChild("MenuArrow", true), dock.root:FindFirstChild("Tray", true)
	check(dock.folded() and not tray.Visible, `{at}: a new layout brings the menu back`)
	arrow.Activated:Fire()
	arrow.Activated:Fire()
	arrow.Activated:Fire()
	Mock.step(1)
	check(not dock.folded() and tray.Visible and slider.Position == Roblox.UDim2.new(), `{at}: the arrow does not bring it back after quick presses`)

	-- the open chat lies over the upper buttons: those answer nothing, the ones under it still do
	if not layout.compact then
		local over = Mock.Instance.new("Frame")
		over.Position, over.Size = Roblox.UDim2.fromOffset(layout.chat.left, layout.chat.bar), Roblox.UDim2.fromOffset(layout.chat.width, layout.screen.h / 2 - layout.chat.bar)
		local before = dock.root.Position
		dock.cover(over)
		local off = 0
		for _, button in buttons(dock.root) do
			off += if button.Interactable then 0 else 1
		end
		check(off > 0 and off < 8, `{at}: {off} buttons are off under the chat`)
		over.Size = Roblox.UDim2.fromOffset(layout.chat.width, layout.screen.h)
		Mock.step(0.1)
		for _, button in buttons(dock.root) do
			check(not button.Interactable, `{at}: {button.Name} can be pressed through the chat`)
		end
		check(not arrow.Interactable and dock.root.Position == before, `{at}: the chat moves the menu, or its arrow can be pressed through it`)
		dock.cover(nil)
		for _, button in buttons(dock.root) do
			check(button.Interactable, `{at}: {button.Name} stays off after the chat shuts`)
		end
	end
	page:Destroy()
end
print("OK: the menu tray")
