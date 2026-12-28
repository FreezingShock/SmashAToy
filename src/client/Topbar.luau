-- The game's buttons in Roblox's own top bar: Chat, News and Menu, to the right of whatever Roblox has there
-- (its menu, a microphone, a camera). Drawn by TopbarPlus (Vendor/TopbarPlus, never edited), so they look,
-- move and fold like Roblox's own on every screen. This file is the only one that talks to it.
--
--   Chat, News   each opens a page under the bar (Chat.luau); the same button shuts it
--   Menu         drops down Settings, What's new and Invite friends
--
-- They end before the health bar in the middle. With less room News and then Chat move into Menu.
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local ArtSheet = require(Shared:WaitForChild("ArtSheet"))

local Art = require(script.Parent.Art)
local Device = require(script.Parent.Device)
local Icon = require(script.Parent.Vendor.TopbarPlus) :: any

local Topbar = {}

Topbar.Side = 44 -- real pixels, like Roblox's own; the add-on sets both
Topbar.Gap = 8

-- the keys, for a keyboard. HOW TO PLAY lists them (Controls.Shortcuts)
Topbar.Keys = { chat = Enum.KeyCode.Slash, news = Enum.KeyCode.N, menu = Enum.KeyCode.M, settings = Enum.KeyCode.O }

type Actions = { settings: () -> (), changelog: () -> (), invite: () -> () }

-- the chat sets this: the player pressed Chat or News
Topbar.onPage = function(_page: string) end
-- the drop-down opened: a page would lie under it
Topbar.onMenu = function(_open: boolean) end

local RED = Color3.fromRGB(240, 56, 74)

local started = false
local actions: Actions? = nil
local menu: any = nil
local pages: { [string]: any } = {} -- the buttons
local rows: { [string]: any } = {} -- the same two in the menu, for when there is no room
local counts: { [string]: string? } = {}
local seen = 3 -- how many of the three buttons fit
local showing = false

local function cell(icon: any, name: string, state: string)
	local info = ArtSheet.topbar
	icon:modifyTheme({
		{ "IconImage", "ImageRectOffset", Vector2.new(info.cells[name][1], info.cells[name][2]), state },
		{ "IconImage", "ImageRectSize", Vector2.new(info.cell, info.cell), state },
	})
end

local function picture(icon: any, name: string, selected: string?)
	if Art.ready("topbar") then
		icon:setImage("rbxassetid://" .. (require(Shared:WaitForChild("ArtIds")) :: any).topbar)
		cell(icon, name, "Deselected") -- the open and the pointed-at look take it over from here
		if selected then
			cell(icon, selected, "Selected")
		end
	end
end

-- the red number on a button; nil takes it off
local function badge(icon: any, text: string?)
	if icon.shownCount == text then
		return
	end
	local had = icon.shownCount
	icon.shownCount = text
	if not text then
		icon:clearNotices()
		return
	end
	icon:setNoticeLabel(text)
	if not had then
		-- it stays until we take it off: opened from the keyboard or by a finger, the count decides
		icon:notify(Instance.new("BindableEvent").Event)
		local ring = icon.notice and icon.notice:FindFirstChildOfClass("UIStroke")
		if ring then
			ring.Thickness, ring.Color = 2, Color3.fromRGB(18, 18, 21)
		end
		-- white with a black edge, like every counter in the game (Nate, 2026-12-27)
		local label = icon.notice and icon.notice:FindFirstChild("NoticeLabel")
		if label and not label:FindFirstChildOfClass("UIStroke") then
			local edge = Instance.new("UIStroke")
			edge.ApplyStrokeMode, edge.LineJoinMode = Enum.ApplyStrokeMode.Contextual, Enum.LineJoinMode.Round
			edge.Thickness, edge.Color = 1.5, Color3.new(0, 0, 0)
			edge.Parent = label
		end
	end
end

local function drawCounts()
	local hidden = 0
	for name, icon in pages do
		badge(icon, counts[name])
		local inMenu = not icon.isEnabled
		rows[name]:setLabel((if name == "chat" then "Chat" else "News") .. (if counts[name] then `  ({counts[name]})` else ""))
		if inMenu and counts[name] then
			hidden += tonumber(counts[name]) or 10
		end
	end
	badge(menu, if hidden <= 0 then nil elseif hidden > 9 then "9+" else tostring(hidden))
end

local function captions()
	local keys = Device.current() == "key"
	for name, icon in { chat = pages.chat, news = pages.news, menu = menu } :: { [string]: any } do
		icon.fakeToggleKey = nil
		icon:setCaption(if name == "chat" then "Chat" elseif name == "news" then "News" else "Menu")
		if keys then
			icon:setCaptionHint(Topbar.Keys[name])
			-- the add-on writes the key's name, "Slash"
			for _, label in icon.caption:GetDescendants() do
				if label:IsA("TextLabel") and label.Text == "Slash" then
					label.Text = "/"
				end
			end
		end
	end
end

-- builds the buttons, once; `parent` ends the listening for a change of device
function Topbar.start(parent: Instance)
	if started then
		return
	end
	started = true
	Icon.highlightKey = false -- the D-pad is the weapon bar's
	Icon.modifyBaseTheme({
		{ "Notice", "BackgroundColor3", RED },
		{ "Notice", "BackgroundTransparency", 0 },
		{ "NoticeLabel", "TextColor3", Color3.new(1, 1, 1) },
		{ "NoticeLabel", "FontFace", Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold) },
	})
	local function page(name: string, order: number, sign: string)
		-- it never shuts by itself: Chat.luau knows what is open, and tells us (Topbar.mark)
		local icon = Icon.new():setName("Topbar_" .. name):setOrder(order):autoDeselect(false)
		picture(icon, sign, sign .. "_on")
		icon.toggled:Connect(function(_on: boolean, source: string?)
			if source == "User" then
				Topbar.onPage(name)
			end
		end)
		pages[name] = icon
	end
	page("chat", 1, "chat")
	page("news", 2, "bell")

	local function row(name: string, text: string, sign: string, press: () -> ()): any
		local icon = Icon.new():setName("Topbar_" .. name):setLabel(text):oneClick()
		picture(icon, sign)
		icon.selected:Connect(function()
			menu:deselect("Row")
			press()
		end)
		return icon
	end
	menu = Icon.new():setName("Topbar_menu"):setOrder(3):autoDeselect(false)
	picture(menu, "menu")
	menu:modifyTheme({ "Dropdown", "MaxIcons", 5 })
	rows.chat = row("row_chat", "Chat", "chat", function()
		Topbar.onPage("chat")
	end)
	rows.news = row("row_news", "News", "bell", function()
		Topbar.onPage("news")
	end)
	menu:setDropdown({
		rows.chat,
		rows.news,
		row("settings", "Settings", "gear", function()
			if actions then
				actions.settings()
			end
		end),
		row("changelog", "What's new", "news", function()
			if actions then
				actions.changelog()
			end
		end),
		row("invite", "Invite friends", "invite", function()
			if actions then
				actions.invite()
			end
		end),
	})
	rows.chat:setEnabled(false)
	rows.news:setEnabled(false)
	menu.selected:Connect(function()
		Topbar.onMenu(true)
	end)
	menu.deselected:Connect(function()
		Topbar.onMenu(false)
	end)
	Icon.setTopbarEnabled(showing)
	Device.watch(parent, captions)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and showing and input.KeyCode == Topbar.Keys.menu then
			if menu.isSelected then
				menu:deselect("Key")
			else
				menu:select("Key")
			end
		end
	end)
end

-- what the rows of the menu do; the play screen sets it
function Topbar.does(new: Actions)
	actions = new
end

-- the buttons show which page is open: "chat", "news" or nil
function Topbar.mark(open: string?)
	for name, icon in pages do
		if name == open then
			icon:select("Game")
		else
			icon:deselect("Game")
		end
	end
	if open and menu then
		menu:deselect("Game")
	end
end

-- the red number on Chat or News; nil takes it off
function Topbar.count(page: string, text: string?)
	if counts[page] ~= text then
		counts[page] = text
		if started then
			drawCounts()
		end
	end
end

function Topbar.show(on: boolean)
	if on == showing then
		return
	end
	showing = on
	if started then
		if not on then
			menu:deselect("Game")
		end
		Icon.setTopbarEnabled(on)
	end
end

function Topbar.shown(): boolean
	return showing
end

-- where our first button starts, in real pixels from the left of the screen
local function start(): (number, number?)
	local gui = Icon.container.TopbarStandard
	local left = gui and gui:FindFirstChild("Left", true) :: GuiObject?
	if left and left.AbsoluteSize and left.AbsoluteSize.X > 0 then
		return left.AbsolutePosition.X, left.AbsolutePosition.X + left.AbsoluteSize.X
	end
	local inset = GuiService.TopbarInset
	return (if inset then inset.Min.X else 64) + Topbar.Gap, nil
end

-- Keeps the buttons left of `limit` (real pixels from the left of the screen): the health bar.
function Topbar.fit(limit: number)
	if not started then
		return
	end
	local from, to = start()
	local room = math.min(limit, to or math.huge) - from
	local fits = math.clamp(math.floor((room + Topbar.Gap) / (Topbar.Side + Topbar.Gap)), 1, 3)
	if fits ~= seen then
		seen = fits
		pages.news:setEnabled(fits >= 3)
		pages.chat:setEnabled(fits >= 2)
		rows.news:setEnabled(fits < 3)
		rows.chat:setEnabled(fits < 2)
		drawCounts()
	end
end

-- calls `changed` when Roblox's own buttons come, go or grow
function Topbar.moved(changed: () -> ())
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(changed)
	local left = Icon.container.TopbarStandard:FindFirstChild("Left", true)
	if left then
		left:GetPropertyChangedSignal("AbsolutePosition"):Connect(changed)
		left:GetPropertyChangedSignal("AbsoluteSize"):Connect(changed)
	end
end

return Topbar
