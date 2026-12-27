-- A small stand-in for the Roblox engine, enough to boot the real server and client scripts
-- under Lune. Property names are checked against Roblox's reflection database.
local Still = require("./still")
local roblox = require("@lune/roblox")
local luau = require("@lune/luau")
local fs = require("@lune/fs")
local serde = require("@lune/serde")

local database = roblox.getReflectionDatabase()
-- classes newer than the list Lune comes with, as Roblox documents them
local NEWER: { [string]: any } = {
	ParticleEmitter2D = { Name = "ParticleEmitter2D", Superclass = "Instance", Properties = {} },
}
for _, name in { "Acceleration", "Blend", "Brightness", "Color", "Drag", "EmissionAngle", "EmissionMode", "EmissionOffset", "EmissionSpread", "Enabled",
	"FlipbookBlendFrames", "FlipbookFramerate", "FlipbookLayout", "FlipbookMode", "FlipbookSizeX", "FlipbookSizeY", "FlipbookStartRandom", "Lifetime",
	"LightInfluence", "LockedToParent", "Rate", "Rotation", "RotSpeed", "Size", "Speed", "SpreadAngle", "Squash", "TextureContent", "TimeScale", "Transparency", "ZIndex" } do
	NEWER.ParticleEmitter2D.Properties[name] = { Name = name }
end
-- and what else is newer than Lune: an enum, and Content (kept as the address itself)
local Enum_ = setmetatable({ ParticleEmitter2DEmissionMode = { Point = "Point", BoundingBox = "BoundingBox" } }, { __index = roblox.Enum :: any })
local Content_ = { fromUri = function(uri: string)
	return { Uri = uri }
end }
local db = {}
function db.GetClass(_, name: string): any
	return NEWER[name] or database:GetClass(name)
end
-- What Roblox refuses and Lune lets through. Seen in Studio 2026-12-24: a size of -9e-16 after rounding made an
-- envelope negative, and half the effects on a screen drew nothing.
local Strict = {}
local function sequenceOf(kind: string): any
	return { new = function(first: any, second: any)
		if type(first) == "table" then
			assert(#first >= 2, kind .. ": requires at least 2 keypoints")
			assert(#first <= 20, kind .. ": max. number of keypoints exceeded")
			assert(first[1].Time == 0, kind .. ": must start at time=0.0")
			assert(math.abs(first[#first].Time - 1) < 1e-4, kind .. ": must end at time=1.0")
			for i, key in first do
				assert(i == 1 or key.Time >= first[i - 1].Time, kind .. ": all keypoints must be ordered by time")
				if kind == "NumberSequence" then
					assert(key.Value == key.Value and key.Envelope == key.Envelope, kind .. ": not a number")
					assert(key.Envelope >= 0, kind .. ": envelope must be non-negative")
				end
			end
			return (roblox :: any)[kind].new(first)
		end
		return if second == nil then (roblox :: any)[kind].new(first) else (roblox :: any)[kind].new(first, second)
	end }
end
Strict.NumberSequence, Strict.ColorSequence = sequenceOf("NumberSequence"), sequenceOf("ColorSequence")
Strict.NumberRange = { new = function(low: number, high: number?)
	assert(low == low and high == high and low <= (high or low), "NumberRange: invalid range")
	return roblox.NumberRange.new(low, high or low)
end }

local Mock = { tracks = {} :: { any }, dressed = {} :: { any }, now = 1000, errors = {} :: { string }, warnings = {} :: { string }, sounds = 0, onEmit = nil :: any, onPrint = nil :: any, lastInput = nil :: any }

-- scheduler ----------------------------------------------------------------
local timers: { { at: number, thread: thread, args: { any } } } = {}
local started = setmetatable({}, { __mode = "k" }) :: { [thread]: boolean } -- threads the scheduler can bring back
local function resume(thread: thread, ...)
	local ok, err = coroutine.resume(thread, ...)
	if not ok then
		table.insert(Mock.errors, tostring(err) .. "\n" .. debug.traceback(thread))
	end
end
local function schedule(delay: number, fn: any, ...)
	local thread = if type(fn) == "thread" then fn else coroutine.create(fn)
	started[thread] = true
	table.insert(timers, { at = Mock.now + delay, thread = thread, args = { ... } })
	return thread
end
local taskLib = {
	spawn = function(fn, ...)
		local thread = if type(fn) == "thread" then fn else coroutine.create(fn)
		started[thread] = true
		resume(thread, ...)
		return thread
	end,
	delay = schedule,
	defer = function(fn, ...)
		return schedule(0, fn, ...)
	end,
	cancel = function(thread)
		assert(thread ~= coroutine.running(), "a thread cannot cancel itself")
		for i = #timers, 1, -1 do
			if timers[i].thread == thread then
				table.remove(timers, i)
			end
		end
		if coroutine.status(thread) == "suspended" then
			coroutine.close(thread)
		end
	end,
	wait = function(seconds: number?)
		-- a suite that waits stops for good, and Lune then calls it a pass
		if not started[coroutine.running()] then
			error("the suite itself would wait here and never go on: call it inside Mock.task.spawn, then Mock.step", 2)
		end
		schedule(seconds or 0, coroutine.running())
		return coroutine.yield()
	end,
}

-- signals --------------------------------------------------------------------
local connections = setmetatable({}, { __mode = "k" }) -- what `typeof` calls a connection, as Roblox does
local function signal()
	local handlers = {}
	local s = {}
	function s.Connect(_, fn)
		table.insert(handlers, fn)
		local connection = {
			Disconnect = function()
				local i = table.find(handlers, fn)
				if i then
					table.remove(handlers, i)
				end
			end,
		}
		connections[connection] = true
		return connection
	end
	function s.Once(_, fn)
		local once
		once = s.Connect(nil, function(...)
			once.Disconnect()
			fn(...)
		end)
		return once
	end
	function s.Fire(_, ...)
		for _, fn in table.clone(handlers) do
			taskLib.spawn(fn, ...)
		end
	end
	function s.Wait()
		taskLib.wait(0.016)
		return 0.016 -- what Heartbeat:Wait hands back
	end
	return s
end
Mock.signal = signal

-- instances ------------------------------------------------------------------
local function classChain(name: string)
	local chain = {}
	local current: string? = name
	while current do
		local class = db:GetClass(current)
		if not class then
			break
		end
		table.insert(chain, class)
		current = class.Superclass
	end
	return chain
end

-- both lookups run for nearly every line of a test, so their answers are kept
local propertyOf: { [string]: any } = {}
local function findProperty(className: string, key: string)
	local name = className .. "." .. key
	if propertyOf[name] == nil then
		propertyOf[name] = false
		for _, class in classChain(className) do
			if class.Properties[key] then
				propertyOf[name] = class.Properties[key]
				break
			end
		end
	end
	return propertyOf[name] or nil
end

local EVENTS = {
	AttributeChanged = true, ChildAdded = true, ChildRemoved = true, DescendantAdded = true, DescendantRemoving = true, CharacterAdded = true, HealthChanged = true, PlayerAdded = true, PlayerRemoving = true,
	Heartbeat = true, RenderStepped = true, OnServerEvent = true, OnClientEvent = true, Triggered = true,
	Activated = true, Focused = true, FocusLost = true, Deactivated = true, Equipped = true, MouseEnter = true, MouseLeave = true, MouseButton1Down = true, MouseButton1Up = true, Unequipped = true, Died = true, InputBegan = true, InputChanged = true, InputEnded = true, TouchPinch = true, LastInputTypeChanged = true, PromptShown = true, PromptHidden = true, PromptTriggered = true, PromptButtonHoldBegan = true, PromptButtonHoldEnded = true,
	PreSimulation = true, MouseButton1Click = true, TouchTap = true, TouchEnded = true, Event = true, SelectionGained = true, SelectionLost = true, Destroying = true, MenuOpened = true, MenuClosed = true,
}

local Instance_ = {}
local methods = {}
local treeChanges = 0 -- anything re-parented, so Raycast knows its list of parts is old

local ancestorsOf: { [string]: { [string]: boolean } } = {}
local function isA(self, name: string): boolean
	local ancestors = ancestorsOf[self.ClassName]
	if not ancestors then
		ancestors = {}
		for _, class in classChain(self.ClassName) do
			ancestors[class.Name] = true
		end
		ancestorsOf[self.ClassName] = ancestors
	end
	return ancestors[name] == true
end

local DEFAULTS: { [string]: any } = {
	Brightness = 1,
	Position = roblox.UDim2.new(), Rotation = 0, Interactable = true, AnchorPoint = roblox.Vector2.zero,
	Anchored = false, CanCollide = true, CanQuery = true, Transparency = 0, Enabled = true, Visible = true,
	CanvasPosition = roblox.Vector2.zero, CameraType = nil, WalkSpeed = 16, JumpPower = 50, JumpHeight = 7.2,
	Health = 100, CameraMaxZoomDistance = 128, CameraMinZoomDistance = 0.5, MoveDirection = roblox.Vector3.zero, CameraOffset = roblox.Vector3.zero, CFrame = roblox.CFrame.new(), Size = roblox.Vector3.new(4, 1, 2),
	AbsolutePosition = roblox.Vector2.zero, AbsoluteSize = roblox.Vector2.zero,
	KeyboardKeyCode = roblox.Enum.KeyCode.E, GamepadKeyCode = roblox.Enum.KeyCode.ButtonX, HoldDuration = 0, ClickablePrompt = true,
	LocalTransparencyModifier = 0, TextureID = "", TextureId = "",
	AssemblyLinearVelocity = roblox.Vector3.zero, AssemblyAngularVelocity = roblox.Vector3.zero,
	TimeLength = 0, TimePosition = 0, Playing = false,
}

local PART: { [string]: any } = { Color = roblox.Color3.fromRGB(163, 162, 165), Material = roblox.Enum.Material.Plastic, Reflectance = 0, Shape = roblox.Enum.PartType.Block }

local meta = {}
meta.__index = function(self, key)
	if methods[key] then
		return methods[key]
	end
	local props = rawget(self, "_props")
	if key == "Parent" then
		return rawget(self, "_parent")
	end
	if key == "Position" and isA(self, "BasePart") then
		return (props.CFrame or DEFAULTS.CFrame).Position
	end
	if props[key] ~= nil then
		return props[key]
	end
	if EVENTS[key] then
		props[key] = signal()
		return props[key]
	end
	for _, child in rawget(self, "_children") do
		if rawget(child, "_props").Name == key then
			return child
		end
	end
	local property = findProperty(self.ClassName, key)
	if property then
		if PART[key] and isA(self, "BasePart") then
			return PART[key]
		end
		return DEFAULTS[key]
	end
	error(`{key} is not a valid member of {self.ClassName} "{props.Name}"`, 2)
end
meta.__newindex = function(self, key, value)
	if key == "Parent" then
		local old = rawget(self, "_parent")
		if old then
			local i = table.find(rawget(old, "_children"), self)
			if i then
				table.remove(rawget(old, "_children"), i)
			end
		end
		rawset(self, "_parent", value)
		local removed = old and old ~= value and rawget(old, "_props").ChildRemoved
		if removed then
			removed:Fire(self)
		end
		local above = if old ~= value then old else nil
		while above do
			local leaving = rawget(above, "_props").DescendantRemoving
			if leaving then
				leaving:Fire(self)
			end
			above = rawget(above, "_parent")
		end
		treeChanges += 1
		if value then
			assert(not rawget(self, "_destroyed"), "parenting a destroyed instance")
			table.insert(rawget(value, "_children"), self)
			value.ChildAdded:Fire(self)
			local node = value
			while node do
				local added = rawget(node, "_props").DescendantAdded
				if added then -- once for the object and once for everything already in it
					added:Fire(self)
					for _, inside in methods.GetDescendants(self) do
						added:Fire(inside)
					end
				end
				node = rawget(node, "_parent")
			end
		end
		return
	end
	-- Roblox refuses a wrong type and the script stops there; a string LayoutOrder once emptied a window
	if key == "LayoutOrder" or key == "ZIndex" then
		assert(type(value) == "number", `{key} on {self.ClassName} must be a number, not {value}`)
	end
	local props = rawget(self, "_props")
	local watched = rawget(self, "_watched")
	if watched and watched[key] and props[key] ~= value then
		props[key] = value
		watched[key]:Fire()
		return
	end
	if key == "Position" and isA(self, "BasePart") then
		local cf = props.CFrame or DEFAULTS.CFrame
		props.CFrame = cf - cf.Position + value
		return
	end
	-- a property already there was put in by the mock itself (callbacks are not in the class list)
	if props[key] == nil and not (self.ClassName == "DataModel") and not findProperty(self.ClassName, key) and key ~= "Name" then
		error(`cannot set unknown property {key} on {self.ClassName}`, 2)
	end
	props[key] = value
end

function Instance_.new(className: string, parent: any?)
	assert(db:GetClass(className), "unknown class " .. tostring(className))
	local object = setmetatable({
		ClassName = className,
		_props = { Name = className },
		_children = {},
		_attributes = {},
	}, meta)
	if className == "BindableFunction" then
		rawget(object, "_props").OnInvoke = false -- a callback, so not in the class list
	end
	if parent then
		object.Parent = parent
	end
	return object
end

-- of a WorldModel; the Workspace has its own below
function methods.BulkMoveTo(_, parts, frames)
	for i, part in parts do
		part.CFrame = frames[i]
	end
end
function methods.Clear() end -- a Trail or an emitter forgetting what it drew
function methods.Play() end -- a Sound in the world makes no noise here
-- a Sound goes on or stops; its clock only moves when a suite moves it (tests/music.luau)
function methods.Resume(self)
	self.Playing = true
end
function methods.Pause(self)
	self.Playing = false
end
function methods.MoveTo() end -- a Humanoid walks nowhere here
function methods.SetTextureOffset() end -- where a Beam's picture starts
-- toward the sun, close to Roblox's own: up at noon, sinking toward -X
function methods.GetSunDirection(self)
	local turn = (self.ClockTime or 14) / 24 * math.pi * 2
	return roblox.Vector3.new(math.sin(turn), -math.cos(turn), -0.25).Unit
end
function methods.GetMoonDirection(self)
	return -methods.GetSunDirection(self)
end
function methods.IsA(self, name)
	return isA(self, name)
end
function methods.GetChildren(self)
	return table.clone(rawget(self, "_children"))
end
function methods.GetDescendants(self)
	local out = {}
	local function walk(node)
		for _, child in rawget(node, "_children") do
			table.insert(out, child)
			walk(child)
		end
	end
	walk(self)
	return out
end
function methods.FindFirstChild(self, name, recursive)
	for _, child in rawget(self, "_children") do
		if rawget(child, "_props").Name == name then
			return child
		end
	end
	if recursive then
		for _, child in rawget(self, "_children") do
			local found = methods.FindFirstChild(child, name, true)
			if found then
				return found
			end
		end
	end
	return nil
end
function methods.FindFirstChildOfClass(self, className)
	for _, child in rawget(self, "_children") do
		if child.ClassName == className then
			return child
		end
	end
	return nil
end
function methods.FindFirstChildWhichIsA(self, className)
	for _, child in rawget(self, "_children") do
		if child:IsA(className) then
			return child
		end
	end
	return nil
end
function methods.WaitForChild(self, name, timeout)
	local found = methods.FindFirstChild(self, name)
	local deadline = Mock.now + (timeout or 10)
	while not found and Mock.now < deadline do
		taskLib.wait(0.05)
		found = methods.FindFirstChild(self, name)
	end
	assert(found or timeout, "WaitForChild gave up on " .. name)
	return found
end
function methods.Destroy(self)
	local destroying = rawget(self, "_props").Destroying
	if destroying then
		destroying:Fire()
	end
	self.Parent = nil
	rawset(self, "_destroyed", true)
	for _, child in methods.GetChildren(self) do
		methods.Destroy(child)
	end
end
local sources: { [any]: string } = {} -- the text of each script
-- as in Roblox: listeners stay with the original, and joints inside the copy join the copy's parts
local function clone(self, twins)
	local copy = Instance_.new(self.ClassName)
	twins[self] = copy
	sources[copy] = sources[self]
	for key, value in rawget(self, "_props") do
		if key ~= "PrimaryPart" and not (type(value) == "table" and rawget(value, "Connect") and rawget(value, "Fire")) then
			rawget(copy, "_props")[key] = value
		end
	end
	for name, value in rawget(self, "_attributes") do
		rawget(copy, "_attributes")[name] = value
	end
	for _, child in rawget(self, "_children") do
		local twin = clone(child, twins)
		twin.Parent = copy
		if child == rawget(self, "_props").PrimaryPart then
			copy.PrimaryPart = twin
		end
	end
	return copy
end
function methods.Clone(self)
	local twins = {}
	local copy = clone(self, twins)
	for _, twin in twins do
		local props = rawget(twin, "_props")
		for _, key in { "Part0", "Part1", "Attachment0", "Attachment1", "Adornee" } do
			props[key] = twins[props[key]] or props[key]
		end
	end
	return copy
end
function methods.FindFirstAncestorWhichIsA(self, class: string)
	local at = self.Parent
	while at do
		if at:IsA(class) then
			return at
		end
		at = at.Parent
	end
	return nil
end
function methods.FindFirstAncestor(self, name: string)
	local node = rawget(self, "_parent")
	while node and node.Name ~= name do
		node = rawget(node, "_parent")
	end
	return node
end
function methods.FindFirstAncestorOfClass(self, class: string)
	local node = rawget(self, "_parent")
	while node and node.ClassName ~= class do
		node = rawget(node, "_parent")
	end
	return node
end
-- axis-aligned, ignoring part rotation: enough for the flat test models
function methods.GetBoundingBox(self)
	local low, high
	for _, d in methods.GetDescendants(self) do
		if isA(d, "BasePart") then
			local a, b = d.Position - d.Size / 2, d.Position + d.Size / 2
			low = if low then low:Min(a) else a
			high = if high then high:Max(b) else b
		end
	end
	return roblox.CFrame.new((low + high) / 2), high - low
end
function methods.ClearAllChildren(self)
	for _, child in methods.GetChildren(self) do
		methods.Destroy(child)
	end
end
local tagged: { [string]: { any } } = {}
local tagSignals: { [string]: any } = {}
-- both instance:AddTag(tag) and CollectionService:AddTag(object, tag), which finds this first
function methods.AddTag(self, a, b)
	local object, tag = if b then a else self, if b then b else a
	tagged[tag] = tagged[tag] or {}
	if not table.find(tagged[tag], object) then
		table.insert(tagged[tag], object)
		if tagSignals[tag] then
			tagSignals[tag]:Fire(object)
		end
	end
end
function methods.HasTag(self, tag)
	return table.find(tagged[tag] or {}, self) ~= nil
end
function methods.GetFullName(self)
	local up = rawget(self, "_parent")
	return if up then `{up:GetFullName()}.{self.Name}` else self.Name
end
function methods.GetTags(self)
	local out = {}
	for tag, list in tagged do
		if table.find(list, self) then
			table.insert(out, tag)
		end
	end
	return out
end
function methods.RemoveTag(self, tag)
	local list = tagged[tag] or {}
	local at = table.find(list, self)
	if at then
		table.remove(list, at)
	end
end
function methods.SetAttribute(self, name, value)
	local old = rawget(self, "_attributes")[name]
	rawget(self, "_attributes")[name] = value
	local watched = rawget(self, "_attributeSignals")
	if old ~= value and watched and watched[name] then
		watched[name]:Fire()
	end
	local changed = rawget(self, "_props").AttributeChanged
	if old ~= value and changed then
		changed:Fire(name)
	end
end
function methods.GetAttributeChangedSignal(self, name)
	local watched = rawget(self, "_attributeSignals") or {}
	rawset(self, "_attributeSignals", watched)
	watched[name] = watched[name] or signal()
	return watched[name]
end
function methods.GetScale(self)
	return rawget(self, "_scale") or 1
end
-- about the pivot, as in Roblox
function methods.ScaleTo(self, scale)
	local by = scale / methods.GetScale(self)
	rawset(self, "_scale", scale)
	local pivot = methods.GetPivot(self)
	for _, d in methods.GetDescendants(self) do
		if isA(d, "BasePart") then
			local offset = pivot:ToObjectSpace(d.CFrame)
			d.Size *= by
			d.CFrame = pivot * (offset - offset.Position + offset.Position * by)
		end
	end
end
function methods.GetAttributes(self)
	return table.clone(self._attributes)
end
function methods.GetAttribute(self, name)
	return rawget(self, "_attributes")[name]
end
function methods.IsDescendantOf(self, other)
	local node = self.Parent
	while node and node ~= other do
		node = node.Parent
	end
	return node ~= nil
end
function methods.GetPropertyChangedSignal(self, name)
	local watched = rawget(self, "_watched") or {}
	rawset(self, "_watched", watched)
	watched[name] = watched[name] or signal()
	return watched[name]
end
function methods.SetNetworkOwner(self, _owner)
	assert(isA(self, "BasePart") and not self.Anchored, "SetNetworkOwner needs an unanchored part in the world")
end
function methods.GetPivot(self)
	if isA(self, "BasePart") then
		return self.CFrame
	end
	local primary = rawget(self, "_props").PrimaryPart
	if primary then
		return primary.CFrame
	end
	local set = rawget(self, "_props").WorldPivot
	if set then
		return set
	end
	for _, d in methods.GetDescendants(self) do
		if isA(d, "BasePart") then
			return d.CFrame
		end
	end
	return roblox.CFrame.new()
end
-- who a model always stays loaded for
function methods.AddPersistentPlayer(self, player)
	assert(player:IsDescendantOf(Mock.game), "PersistentPerPlayer player isn't in datamodel")
	local list = rawget(self, "_persistent") or {}
	rawset(self, "_persistent", list)
	table.insert(list, player)
end
function methods.RemovePersistentPlayer(self, player)
	assert(player:IsDescendantOf(Mock.game), "PersistentPerPlayer player isn't in datamodel")
	local list = rawget(self, "_persistent") or {}
	local i = table.find(list, player)
	if i then
		table.remove(list, i)
	end
end
function methods.GetPersistentPlayers(self)
	return table.clone(rawget(self, "_persistent") or {})
end
function methods.GetScale(self)
	return rawget(self, "_scale") or 1
end
-- every part's size and place about the pivot; joints are left alone
function methods.ScaleTo(self, scale)
	local by = scale / methods.GetScale(self)
	local pivot = methods.GetPivot(self)
	for _, d in methods.GetDescendants(self) do
		if isA(d, "BasePart") then
			local at = pivot:ToObjectSpace(d.CFrame)
			d.Size = d.Size * by
			d.CFrame = pivot * (at.Rotation + at.Position * by)
		end
	end
	rawset(self, "_scale", scale)
end
function methods.LoadAnimation()
	return { Looped = false, Play = function() end, Stop = function() end }
end
function methods.PivotTo(self, target)
	local delta = target * methods.GetPivot(self):Inverse()
	if isA(self, "BasePart") then
		self.CFrame = target
	elseif rawget(self, "_props").WorldPivot then
		self.WorldPivot = target
	end
	for _, d in methods.GetDescendants(self) do
		if isA(d, "BasePart") then
			d.CFrame = delta * d.CFrame
		end
	end
end
-- remotes, humanoids, players
local function checkPayload(value, path)
	local kind = typeof(value)
	if kind == "table" and getmetatable(value) == nil then
		local strings, numbers = 0, 0
		for k, v in value do
			if type(k) == "number" then
				numbers += 1
			else
				strings += 1
			end
			checkPayload(v, path .. "." .. tostring(k))
		end
		assert(strings == 0 or numbers == 0, "mixed table sent over a remote at " .. path)
		assert(numbers == 0 or numbers == #value, "sparse array sent over a remote at " .. path)
	end
	assert(kind ~= "function" and kind ~= "thread", "cannot send a " .. kind .. " at " .. path)
end
-- an instance the client does not have (streamed out, or never parented) arrives as nil, as in Roblox
local function received(value)
	if type(value) ~= "table" then
		return value
	elseif getmetatable(value) == meta then
		return if value:IsDescendantOf(Mock.game) then value else nil
	elseif getmetatable(value) ~= nil then
		return value
	end
	local out = {}
	for k, v in value do
		out[k] = received(v)
	end
	return out
end
-- strangers, unless a suite says otherwise
-- a suite sets `Mock.joinData[userId]` for a player who came through an invite
Mock.joinData = {} :: { [number]: any }
function methods.GetJoinData(self): any
	return Mock.joinData[self.UserId] or {}
end
-- how often Roblox's invite window was opened
Mock.invites = 0
function methods.CanSendGameInviteAsync(_self, _player): boolean
	return true
end
function methods.PromptGameInvite(_self, _player)
	Mock.invites += 1
end
function methods.IsFriendsWithAsync(self, id: number): boolean
	return Mock.friends ~= nil and Mock.friends(self, id)
end
function methods.FireClient(self, player, ...)
	for _, v in { ... } do
		checkPayload(v, "arg")
	end
	if Mock.onSent then
		Mock.onSent(player, ...) -- for a suite with more than one player
	end
	if player == Mock.localPlayer then
		local args = { ... }
		for i, v in args do
			args[i] = received(v)
		end
		schedule(0, function()
			-- a "state" message only says what changed: suites read the whole one from Mock.state
			if args[1] == "state" then
				local message = args[2]
				local state = if message.whole then {} else table.clone(Mock.state or {})
				for key, value in message do
					if key ~= "gone" and key ~= "whole" then
						state[key] = value
					end
				end
				for _, key in message.gone or {} do
					state[key] = nil
				end
				Mock.state = state
			end
			self.OnClientEvent:Fire(table.unpack(args))
		end)
	end
end
function methods.FireServer(self, ...)
	local args = { ... }
	for _, v in args do
		checkPayload(v, "arg")
	end
	schedule(0.03, function()
		self.OnServerEvent:Fire(Mock.localPlayer, table.unpack(args))
	end)
end
function methods.EquipTool(self, tool)
	methods.UnequipTools(self)
	tool.Parent = rawget(self, "_parent")
	tool.Equipped:Fire()
end
function methods.UnequipTools(self)
	for _, child in methods.GetChildren(rawget(self, "_parent")) do
		if child.ClassName == "Tool" then
			child.Parent = Mock.localPlayer:FindFirstChildOfClass("Backpack")
			child.Unequipped:Fire()
		end
	end
end
function methods.Invoke(self, ...)
	return rawget(self, "_props").OnInvoke(...)
end
function methods.GetMouse(_)
	if Mock.mouse and not Mock.mouse.UnitRay then
		-- pointing straight down at whatever the test aimed at
		local mouse = Mock.mouse
		return setmetatable({}, { __index = function(_, key)
			return if key == "UnitRay"
				then { Origin = mouse.Hit.Position + roblox.Vector3.new(0, 30, 0), Direction = roblox.Vector3.new(0, -1, 0) }
				else mouse[key]
		end })
	end
	return Mock.mouse
end
function methods.GetNetworkPing()
	return Mock.ping or 0
end
function methods.Kick(self, reason)
	if Mock.onKick then
		Mock.onKick(self, reason)
	else
		table.insert(Mock.errors, "kicked: " .. reason)
	end
end
function methods.SetExperimentalFeatures() end
-- a track that plays for a second
function methods.LoadAnimation(self, animation)
	local track: any = { Animation = animation, IsPlaying = false, Length = 1, Looped = false, Speed = 1 }
	function track.Play(it, _fade, _weight, speed)
		it.IsPlaying, it.Speed = true, speed or 1
	end
	function track.Stop(it)
		it.IsPlaying = false
	end
	function track.AdjustSpeed(it, speed)
		it.Speed = speed
	end
	table.insert(Mock.tracks, track)
	return track
end
-- a stand-in for the avatar Roblox dresses: a hat on the head, a shirt and a face
function methods.CreateHumanoidModelFromDescriptionAsync(_, description, rig)
	table.insert(Mock.dressed, description)
	local model = Instance_.new("Model")
	local head = Instance_.new("Part", model)
	head.Name = "Head"
	Instance_.new("Attachment", head).Name = "HatAttachment"
	local torso = Instance_.new("Part", model)
	torso.Name = "Torso"
	Instance_.new("Attachment", torso).Name = "BodyBackAttachment"
	Instance_.new("Decal", head).Texture = `rbxassetid://{description.Face}`
	local hat = Instance_.new("Accessory", model)
	local handle = Instance_.new("Part", hat)
	handle.Name = "Handle"
	handle.Shape = roblox.Enum.PartType.Ball -- a hat is a mesh: no flat faces to find
	local weld = Instance_.new("Weld", handle)
	weld.Part0, weld.Part1 = handle, head
	weld.C0, weld.C1 = roblox.CFrame.new(), roblox.CFrame.new(0, -0.5, 0)
	Instance_.new("LocalScript", hat)
	Instance_.new("Shirt", model)
	return model
end
-- Particles on a screen draw from numbers of their own, as a player's screen does in the real game: a new effect
-- then changes no toy, charm or payout in any suite.
local dressed = 1
local function dressing(low: number?, high: number?): number
	dressed = (dressed * 48271) % 2147483647
	local share = dressed / 2147483647
	return if low and high then low + math.floor(share * (high - low + 1)) elseif low then 1 + math.floor(share * low) else share
end
function methods.Emit(self, count)
	if self.ClassName == "ParticleEmitter2D" then
		-- what it was asked for, for suites and for the pictures of tools/ui-preview
		local shots = rawget(self, "_shots") or {}
		rawset(self, "_shots", shots)
		local holder = self.Parent
		local shot = { t = Mock.now, n = count, seed = dressing(1, 2 ^ 30), props = table.clone(rawget(self, "_props")), at = holder and holder.Position }
		table.insert(shots, shot)
		if Mock.onEmit2D then
			Mock.onEmit2D(self, count, shot)
		end
		return
	end
	if Mock.onEmit then
		Mock.onEmit(self, count)
	end
end
function methods.InputHoldBegin(self)
	self.Triggered:Fire(Mock.localPlayer)
end
function methods.InputHoldEnd() end

-- world ----------------------------------------------------------------------
local game = Instance_.new("DataModel")
local services: { [string]: any } = {}
local function service(name: string, extra: { [string]: any }?)
	local s = services[name]
	if not s then
		s = Instance_.new(if db:GetClass(name) then name else "Folder")
		rawget(s, "_props").Name = name
		s.Parent = game
		services[name] = s
	end
	for key, value in extra or {} do
		rawget(s, "_props")[key] = value
	end
	return s
end

local workspace = service("Workspace", { Gravity = 196.2 })
rawget(workspace, "_props").GetServerTimeNow = function()
	return Mock.now
end
local camera = Instance_.new("Camera")
rawget(camera, "_props").ViewportSize = roblox.Vector2.new(1280, 720)
rawget(camera, "_props").FieldOfView = 70
rawget(camera, "_props").Focus = roblox.CFrame.new(0, 0, -5)
rawget(camera, "_props").WorldToViewportPoint = function(self, point)
	local seen, view = self.CFrame:PointToObjectSpace(point), self.ViewportSize
	local depth = -seen.Z
	local perPixel = view.Y / 2 / math.tan(math.rad(self.FieldOfView) / 2) / math.max(depth, 1e-3)
	local x, y = view.X / 2 + seen.X * perPixel, view.Y / 2 - seen.Y * perPixel
	return roblox.Vector3.new(x, y, depth), depth > 0 and x >= 0 and y >= 0 and x <= view.X and y <= view.Y
end
-- straight ahead of the camera, whatever the pixel: suites that click things set their own
local function pixelRay(self)
	return { Origin = self.CFrame.Position, Direction = self.CFrame.LookVector }
end
rawget(camera, "_props").WorldToScreenPoint = rawget(camera, "_props").WorldToViewportPoint
rawget(camera, "_props").ScreenPointToRay = pixelRay
rawget(camera, "_props").ViewportPointToRay = pixelRay
rawget(workspace, "_props").CurrentCamera = camera
rawget(workspace, "_props").BulkMoveTo = function(_, parts, frames)
	for i, part in parts do
		part.CFrame = frames[i]
	end
end
-- the sun rays cast constantly, so theirs look at a copy of the map up to a minute old
local sunCast: any, sunCastUntil = nil, 0
-- Every part under the workspace in tree order, listed again only when something was re-parented, and
-- each one's centre and reach kept until it moves. The hall has thousands of parts, so a cast that
-- walked the tree and turned the ray into each part's space took a tenth of a second.
local listed: { any }, listedAt = {}, -1
local bounds: { [any]: any } = setmetatable({}, { __mode = "k" }) :: any
local function parts(): { any }
	if listedAt ~= treeChanges then
		listed, listedAt = {}, treeChanges
		local function walk(node)
			for _, child in rawget(node, "_children") do
				if isA(child, "BasePart") then
					table.insert(listed, child)
				end
				walk(child)
			end
		end
		walk(workspace)
	end
	return listed
end
local function skipped(part: any, skip: { any }): boolean
	local node = part
	while node and node ~= workspace do
		if table.find(skip, node) then
			return true
		end
		node = rawget(node, "_parent")
	end
	return false
end
-- hits the boxes of parts, whatever their shape; honours CanQuery and an exclude list
rawget(workspace, "_props").Raycast = function(self, from, along, params)
	local skip = params and params.FilterDescendantsInstances or {}
	if skip[1] and skip[1].Name == "SunAir" then
		if not sunCast or Mock.now > sunCastUntil then
			sunCast, sunCastUntil = Still(self, skip[1]), Mock.now + 60
		end
		return sunCast(from, along)
	end
	local best, found, normal = 1, nil, nil
	local fx, fy, fz, dx, dy, dz = from.X, from.Y, from.Z, along.X, along.Y, along.Z
	local long = math.max(1e-12, dx * dx + dy * dy + dz * dz)
	for _, child in parts() do
		local props = rawget(child, "_props")
		local cf, size = props.CFrame or DEFAULTS.CFrame, props.Size or DEFAULTS.Size
		local known = bounds[child]
		if not known or not rawequal(known.cf, cf) or not rawequal(known.size, size) then
			local at = cf.Position
			known = { cf = cf, size = size, x = at.X, y = at.Y, z = at.Z, reach = (size.X ^ 2 + size.Y ^ 2 + size.Z ^ 2) / 4 + 0.01 }
			bounds[child] = known
		end
		-- most parts are nowhere near the ray: rule them out with plain numbers
		local ox, oy, oz = known.x - fx, known.y - fy, known.z - fz
		local t = math.clamp((ox * dx + oy * dy + oz * dz) / long, 0, 1)
		ox, oy, oz = ox - dx * t, oy - dy * t, oz - dz * t
		if ox * ox + oy * oy + oz * oz > known.reach or props.CanQuery == false or skipped(child, skip) then
			continue
		end
		local a, d = cf:PointToObjectSpace(from), cf:VectorToObjectSpace(along)
		local near, far, side = 0, best, nil
		for _, axis in { "X", "Y", "Z" } do
			local half = (size :: any)[axis] / 2
			if math.abs(d[axis]) < 1e-9 then
				if math.abs(a[axis]) > half then
					near, far = 1, 0
				end
			else
				local one, two = (-half - a[axis]) / d[axis], (half - a[axis]) / d[axis]
				if math.min(one, two) > near then
					near, side = math.min(one, two), roblox.Vector3.new(if axis == "X" then -math.sign(d.X) else 0, if axis == "Y" then -math.sign(d.Y) else 0, if axis == "Z" then -math.sign(d.Z) else 0)
				end
				far = math.min(far, math.max(one, two))
			end
		end
		-- like Roblox, a ray that starts inside a part does not hit it
		if near > 0 and near <= far then
			best, found, normal = near, child, cf:VectorToWorldSpace(side)
		end
	end
	return if found then { Instance = found, Position = from + along * best, Normal = normal, Distance = along.Magnitude * best } else nil
end
-- nothing is ever near, unless a suite says otherwise: looking through the whole mock map is slow
rawget(workspace, "_props").GetPartBoundsInRadius = function()
	return {}
end
rawget(workspace, "_props").Terrain = Instance_.new("Terrain", workspace)

local players = service("Players")
rawget(players, "_props").GetPlayerByUserId = function(_, id)
	for _, player in players:GetChildren() do
		if player.UserId == id then
			return player
		end
	end
	return nil
end
rawget(players, "_props").GetPlayers = function()
	return players:GetChildren()
end
rawget(players, "_props").GetPlayerFromCharacter = function(_, character)
	for _, player in players:GetChildren() do
		if player.Character == character then
			return player
		end
	end
	return nil
end
service("ReplicatedStorage")
service("ServerScriptService")
Mock.studio = true
Mock.service = service -- for a suite that needs a stand-in of its own
Mock.log = {} :: { { message: string, messageType: any } }
local renderSteps: { any } = {}
service("RunService", {
	IsStudio = function() return Mock.studio end,
	-- one Lua state plays both sides, so a test says which side it is on
	IsServer = function() return Mock.serverSide end,
	BindToRenderStep = function(_, name, priority, fn)
		table.insert(renderSteps, { name = name, priority = priority, fn = fn })
		table.sort(renderSteps, function(a, b)
			return a.priority < b.priority
		end)
	end,
	UnbindFromRenderStep = function(_, name)
		for i = #renderSteps, 1, -1 do
			if renderSteps[i].name == name then
				table.remove(renderSteps, i)
			end
		end
	end,
})
Mock.serverSide = true
service("LogService", { GetLogHistory = function() return Mock.log end })
-- what this pretend Roblox account owns and was asked to buy
Mock.account = { passes = {}, prompts = {}, restricted = false }
service("MarketplaceService", {
	PromptGamePassPurchase = function(_, _player, id)
		table.insert(Mock.account.prompts, { kind = "pass", id = id })
	end,
	PromptProductPurchase = function(_, _player, id)
		table.insert(Mock.account.prompts, { kind = "product", id = id })
	end,
	UserOwnsGamePassAsync = function(_, _user, id)
		return Mock.account.passes[id] ~= nil and Mock.account.passes[id] ~= false
	end,
	GetPassOwnershipAsync = function(_, _player, id)
		local has = Mock.account.passes[id] -- true, or "trial"
		return { Owned = has == true, Active = has ~= nil and has ~= false }
	end,
	GetProductInfoAsync = function(_, id)
		return Mock.account.prices and Mock.account.prices[id] or { PriceInRobux = id }
	end,
	PromptGamePassPurchaseFinished = signal(),
	PromptProductPurchaseFinished = signal(),
	ProcessReceipt = false,
})
service("PolicyService", {
	GetPolicyInfoForPlayerAsync = function()
		return { ArePaidRandomItemsRestricted = Mock.account.restricted }
	end,
})
-- every sound played, and whether audio files fail to load
Mock.heard = {} :: { { id: string, speed: number } }
Mock.noSounds = false
service("SoundService", { PlayLocalSound = function(_, played)
	Mock.sounds += 1
	table.insert(Mock.heard, { id = played.SoundId, speed = played.PlaybackSpeed, volume = played.Volume })
end })
service("TweenService", {
	Create = function(_, object, _info, goal)
		return {
			Play = function()
				for k, v in goal do
					object[k] = v
				end
			end,
			Cancel = function() end,
			Completed = signal(), -- never fires: what waits for the end of a tween uses task.delay
		}
	end,
	GetValue = function(_, alpha)
		return alpha
	end,
})
-- pictures arrive after this many seconds; an address in `broken` never does
Mock.pictures = { seconds = 0.05, broken = {} :: { [string]: boolean }, order = {} :: { string } }
service("ContentProvider", {
	GetAssetFetchStatus = function()
		return Enum_.AssetFetchStatus.Success
	end,
	PreloadAsync = function(_, list, each)
		for _, object in list do
			if type(object) == "string" or object.ClassName == "Sky" then
				local bare = type(object) == "string"
				taskLib.wait(Mock.pictures.seconds)
				for _, face in if bare then { "" } else { "Bk", "Dn", "Ft", "Lf", "Rt", "Up" } do
					local id = if bare then object else object["Skybox" .. face]
					if each then
						-- Roblox answers Failure for a sky's picture that is asked for by its bare id
						each(id, if bare or Mock.pictures.broken[id] then Enum_.AssetFetchStatus.Failure else Enum_.AssetFetchStatus.Success)
					end
				end
				continue
			end
			if object.ClassName == "Sound" then
				object.IsLoaded = not Mock.noSounds
				continue
			end
			local image = object.Image
			table.insert(Mock.pictures.order, image)
			taskLib.wait(Mock.pictures.seconds)
			if not Mock.pictures.broken[image] then
				object.IsLoaded = true
			end
		end
	end,
})
local bound: { [string]: any } = {}
Mock.bound = bound
service("ContextActionService", {
	BindActionAtPriority = function(_, name, fn)
		bound[name] = fn
	end,
	UnbindAction = function(_, name)
		bound[name] = nil
	end,
})
service("ProximityPromptService")
service("CollectionService", {
	GetTagged = function(_, tag)
		local out = {}
		for _, object in tagged[tag] or {} do
			if not rawget(object, "_destroyed") then
				table.insert(out, object)
			end
		end
		return out
	end,
	GetInstanceAddedSignal = function(_, tag)
		tagSignals[tag] = tagSignals[tag] or signal()
		return tagSignals[tag]
	end,
	GetInstanceRemovedSignal = function()
		return signal()
	end,
})
Mock.keys = {} :: { [string]: boolean } -- names of the keys held down
service("UserInputService", {
	GetMouseLocation = function()
		return roblox.Vector2.zero
	end,
	TouchEnabled = false,
	MouseBehavior = roblox.Enum.MouseBehavior.Default,
	GetLastInputType = function()
		return Mock.lastInput
	end,
	GetFocusedTextBox = function()
		return nil
	end,
	IsKeyDown = function(_, key)
		return Mock.keys[key.Name] == true
	end,
})
do
	local chat = service("TextChatService", {
		CanUserChatAsync = function()
			return true
		end,
	})
	rawget(chat, "_props").MessageReceived = signal()
	for _, name in { "ChatWindowConfiguration", "ChatInputBarConfiguration", "BubbleChatConfiguration" } do
		Instance_.new(name, chat)
	end
	local channels = Instance_.new("Folder", chat)
	channels.Name = "TextChannels"
	-- what was sent to the public channel; a suite answers with MessageReceived
	Mock.sent = {}
	local general = Instance_.new("TextChannel", channels)
	general.Name = "RBXGeneral"
	rawget(general, "_props").ShouldDeliverCallback = false
	rawget(general, "_props").SendAsync = function(_, text)
		table.insert(Mock.sent, text)
	end
end
service("StarterGui", { SetCoreGuiEnabled = function() end, GetCore = function()
	return false
end, GetCoreGuiEnabled = function()
	return false
end })
-- Roblox's own strip along the top: its menu button ends at 64, and 58 is how tall it is
service("GuiService", {
	GetGuiInset = function()
		return roblox.Vector2.new(0, 58), roblox.Vector2.zero
	end,
	IsTenFootInterface = function()
		return false
	end,
	SetGameplayPausedNotificationEnabled = function(self, enabled)
		rawset(self, "_pausedNotice", enabled)
	end,
	PreferredTransparency = 1,
	TopbarInset = { Min = roblox.Vector2.new(64, 0), Max = roblox.Vector2.new(1280, 58), Width = 1216, Height = 58 },
})
service("ReplicatedFirst", { RemoveDefaultLoadingScreen = function() end })
rawget(game, "_props").IsLoaded = function() -- on `game` alone: sounds and pictures have their own
	return true
end
service("PhysicsService", {
	RegisterCollisionGroup = function() end,
	CollisionGroupSetCollidable = function() end,
})
-- saved data, by "store/key"; kept as JSON text so it can be compared byte for byte
Mock.saved = {} :: { [string]: string }
Mock.outage = nil :: string? -- while set, every data store request fails with this message
Mock.messaging = true -- false drops cross-server messages

local function datastore(name: string)
	local function request()
		if Mock.outage then
			error(Mock.outage)
		end
	end
	local function read(key)
		local text = Mock.saved[name .. "/" .. key]
		return if text then serde.decode("json", text) else nil
	end
	local function write(key, value)
		-- a real store rejects anything JSON cannot hold
		Mock.saved[name .. "/" .. key] = serde.encode("json", value)
	end
	return {
		GetAsync = function(_, key)
			request()
			return read(key), {}
		end,
		SetAsync = function(_, key, value)
			request()
			assert(not Mock.saveFails, "the store is down")
			write(key, value)
		end,
		UpdateAsync = function(_, key, transform)
			request()
			assert(not Mock.saveFails, "the store is down")
			-- a real write is a moment away: what the game changes meanwhile is still in it
			if Mock.writeDelay then
				taskLib.wait(Mock.writeDelay)
			end
			local value = transform(read(key))
			if value == nil then
				return nil
			end
			write(key, value)
			taskLib.wait() -- a real request yields
			return read(key), {}
		end,
	}
end
service("DataStoreService", {
	GetDataStore = function(_, name)
		return datastore(name)
	end,
})

local topics: { [string]: { any } } = {}
service("MessagingService", {
	SubscribeAsync = function(_, topic, fn)
		topics[topic] = topics[topic] or {}
		table.insert(topics[topic], fn)
		return {
			Disconnect = function()
				local i = table.find(topics[topic], fn)
				if i then
					table.remove(topics[topic], i)
				end
			end,
		}
	end,
	PublishAsync = function(_, topic, data)
		if Mock.messaging then
			for _, fn in table.clone(topics[topic] or {}) do
				schedule(0.1, fn, { Data = data })
			end
		end
	end,
})
-- what the game sent to Roblox's analytics, oldest first (tests/funnels.luau)
Mock.funnels = {}
service("AnalyticsService", {
	LogOnboardingFunnelStepEvent = function(_, player, step, name)
		table.insert(Mock.funnels, { player = player, funnel = "Onboarding", step = step, name = name })
	end,
	LogFunnelStepEvent = function(_, player, funnel, id, step, name)
		table.insert(Mock.funnels, { player = player, funnel = funnel, id = id, step = step, name = name })
	end,
})
local guids = 0
service("HttpService", {
	GenerateGUID = function()
		guids += 1
		return `guid-{guids}`
	end,
})
-- no test reaches Roblox; tests/models.luau puts its own answer here
service("InsertService", {
	LoadAsset = function()
		error("no uploaded models in a test")
	end,
})
service("StarterPlayer", { CharacterWalkSpeed = 16, CharacterJumpPower = 50, CharacterJumpHeight = 7.2 })
rawget(game, "_props").GetService = function(_, name)
	return service(name)
end
local closers = {}
rawget(game, "_props").BindToClose = function(_, fn)
	table.insert(closers, fn)
end
rawget(game, "_props").PlaceId = 1
rawget(game, "_props").JobId = "server-A"
-- runs every shutdown handler at once, as the engine does
function Mock.shutdown()
	for _, fn in closers do
		taskLib.spawn(fn)
	end
end

Mock.game, Mock.workspace, Mock.Instance = game, workspace, Instance_
Mock.task = taskLib

-- scripts --------------------------------------------------------------------
local loaded: { [any]: any } = {}

-- `quiet` is for the winter scripts: their seeded draws leave math.random alone, so the season being on or off does
-- not change what every other suite rolls
local function randoms(quiet: boolean): any
	return {
		-- with a seed it repeats itself, as the real one does
		new = function(seed: number?)
			local state = if seed then (math.floor(seed) * 48271 + 11) % 2147483647 else 0
			local function roll(): number
				local loose = if quiet and seed then 0 else math.random() -- drawn either way, so tests that seed math.random keep their numbers
				if not seed then
					return loose
				end
				state = (state * 48271 + 1) % 2147483647
				return state / 2147483647
			end
			for _ = 1, if seed then 3 else 0 do
				state = (state * 48271 + 1) % 2147483647
			end
			return {
				NextNumber = function(_, a, b)
					return if a then a + roll() * (b - a) else roll()
				end,
				NextInteger = function(_, a, b)
					local loose = if quiet and seed then a else math.random(a, b)
					if not seed then
						return loose
					end
					state = (state * 48271 + 1) % 2147483647
					return math.min(b, a + math.floor(state / 2147483647 * (b - a + 1)))
				end,
				NextUnitVector = function()
					return roblox.Vector3.new(math.random() - 0.5, 1, math.random() - 0.5).Unit
				end,
			}
		end,
	}
end
local random, quietRandom = randoms(false), randoms(true)

local run: (script: any) -> any

-- Packages of other people read properties nobody set, so what they make starts with Roblox's own values
local filled: { [string]: { [string]: any } } = {}
local Whole_ = {
	new = function(className: string, parent: any?)
		local start = filled[className]
		if not start then
			start = {}
			for _, class in classChain(className) do
				for key, value in class.DefaultProperties do
					if start[key] == nil then
						start[key] = value
					end
				end
			end
			start.Name, start.Parent = nil, nil
			start.TextBounds, start.AbsoluteCanvasSize = roblox.Vector2.zero, roblox.Vector2.zero
			filled[className] = start
		end
		local object = Instance_.new(className)
		local props = rawget(object, "_props")
		for key, value in start do
			props[key] = value
		end
		if parent then
			object.Parent = parent
		end
		return object
	end,
}

-- what a script finds as its globals
local function around(script: any): any
	local env: { [string]: any } = {
		game = game,
		workspace = workspace,
		script = script,
		task = taskLib,
		Instance = if script:FindFirstAncestor("TopbarPlus") or script.Name == "TopbarPlus" then Whole_ else Instance_,
		Random = if string.find(script.Name, "Winter") then quietRandom else random,
		RaycastParams = {
			new = function()
				return { FilterDescendantsInstances = {} }
			end,
		},
		OverlapParams = {
			new = function()
				return { FilterDescendantsInstances = {} }
			end,
		},
		TweenInfo = {
			new = function(time, style, direction, _, _, delay)
				return { Time = time or 1, EasingStyle = style, EasingDirection = direction, DelayTime = delay or 0 }
			end,
		},
		typeof = function(v)
			if type(v) == "table" and getmetatable(v) == meta then
				return "Instance"
			elseif type(v) == "table" and connections[v] then
				return "RBXScriptConnection"
			end
			return typeof(v)
		end,
		print = function(...)
			if Mock.onPrint then
				Mock.onPrint(tostring((...))) -- a suite that reads what the game prints (tests/film.luau)
			end
			print(...)
		end,
		warn = function(...)
			table.insert(Mock.warnings, table.concat({ ... }, " "))
		end,
		setmetatable = setmetatable,
		tick = function()
			return Mock.now
		end,
		os = {
			clock = function() return Mock.now end,
			time = function() return 1800000000 + math.floor(Mock.now) end,
		},
		require = function(module)
			if loaded[module] == nil then
				loaded[module] = run(module)
			end
			return loaded[module]
		end,
	}
	for _, name in { "Vector3", "CFrame", "Color3", "UDim2", "UDim", "Vector2", "Rect", "Enum", "NumberRange", "NumberSequence", "NumberSequenceKeypoint", "ColorSequence", "ColorSequenceKeypoint", "Font" } do
		env[name] = (roblox :: any)[name]
	end
	env.Enum = Enum_
	env.NumberSequence, env.ColorSequence, env.NumberRange = Strict.NumberSequence, Strict.ColorSequence, Strict.NumberRange
	env.Content = Content_
	if script.Name == "ScreenLook" then
		env.math = setmetatable({ random = dressing }, { __index = math })
	end
	return env
end
Mock.around = around

function run(script: any): any
	local env = around(script)
	local source = sources[script]
	assert(source, "no source for " .. script.Name)
	if script.Name == "Attribute" then
		return {} -- TopbarPlus naming its maker in the console
	end
	if source:sub(1, 1) == "{" then
		return serde.decode("json", source)
	end
	local module = luau.load(source, { debugName = script.Name, environment = env, injectGlobals = true, codegenEnabled = true })()
	if script.Name == "Janitor" then
		-- it adds its lower case names while walking the same table, and here that walk misses some
		for name, value in table.clone(module.__index) do
			if type(name) == "string" then
				module.__index[string.lower(string.sub(name, 1, 1)) .. string.sub(name, 2)] = value
			end
		end
	end
	if script.Name == "VERSION" then
		module.latestVersion = module.appVersion -- it asks Roblox otherwise
	end
	return module
end
Mock.run = run
-- the same copy of a module the game's own scripts get from require, for tests that change one
function Mock.require(module: any): any
	if loaded[module] == nil then
		loaded[module] = run(module)
	end
	return loaded[module]
end

-- the text of a loaded script, nil for anything else
function Mock.source(script: any): string?
	return sources[script]
end

local function add(parent: any, className: string, name: string, path: string?)
	local object = Instance_.new(className)
	object.Name = name
	object.Parent = parent
	if path then
		sources[object] = fs.readFile(path)
	end
	return object
end

local function addFolder(parent: any, directory: string)
	for _, file in fs.readDir(directory) do
		local path = directory .. "/" .. file
		if fs.isDir(path) then
			-- a folder with an init is a module holding the rest, as Rojo makes it
			local whole = fs.isFile(path .. "/init.luau")
			addFolder(add(parent, if whole then "ModuleScript" else "Folder", file, if whole then path .. "/init.luau" else nil), path)
		elseif file:match("^init%.") == nil then
			add(parent, "ModuleScript", (file:gsub("%.luau$", ""):gsub("%.json$", "")), path)
		end
	end
end

function Mock.loadProject(root: string)
	local shared = add(service("ReplicatedStorage"), "Folder", "Shared")
	addFolder(shared, root .. "/src/shared")
	local server = add(service("ServerScriptService"), "Script", "Game", root .. "/src/server/init.server.luau")
	addFolder(server, root .. "/src/server")
	local client = add(nil, "LocalScript", "Client", root .. "/src/client/init.client.luau")
	addFolder(client, root .. "/src/client")
	add(service("ReplicatedFirst"), "LocalScript", "Loading", root .. "/src/first/Loading.client.luau")
	-- suites start with nothing made on Roblox, so an item is free to try, and give the few they buy ids of their own;
	-- tests/shop.luau checks the real ones, kept in Mock.storeIds
	local ids = Mock.require(shared:FindFirstChild("StoreIds"))
	Mock.storeIds = {}
	for _, group in { "passes", "products", "gifts" } do
		Mock.storeIds[group] = table.clone(ids[group])
		for id in ids[group] do
			ids[group][id] = 0
		end
	end
	-- suites count coins and levels from nothing; tests/start.luau puts Economy.Start back and covers it
	local start = Mock.require(shared:FindFirstChild("Economy")).Start
	Mock.newPlayer = table.clone(start)
	start.coins, start.weapons, start.upgrades = 0, {}, {}
	start.built = {} -- and with a finished Arcade; tests/builds.luau starts from an empty one
	for id in Mock.require(shared:FindFirstChild("Builds")).all() do
		table.insert(start.built, id)
	end
	Mock.client = client
	return server, client, shared
end

-- time -----------------------------------------------------------------------
-- `frame` above 1/60 skips time cheaply, for long waits where nothing moves
function Mock.step(seconds: number, frame: number?)
	local dt = frame or 1 / 60
	local finish = Mock.now + seconds
	while Mock.now < finish - 1e-9 do
		Mock.now += dt
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= Mock.now then
				table.insert(due, 1, table.remove(timers, i))
			end
		end
		for _, t in due do
			if coroutine.status(t.thread) ~= "dead" then -- cancelled by one that ran just before it
				resume(t.thread, table.unpack(t.args))
			end
		end
		services.RunService.Heartbeat:Fire(dt)
		services.RunService.PreSimulation:Fire(dt)
		for _, bound in table.clone(renderSteps) do
			bound.fn(dt)
		end
		services.RunService.RenderStepped:Fire(dt)
		assert(#Mock.errors == 0, Mock.errors[1])
	end
end

-- where a BillboardGui is drawn from. As Studio does it (seen 2026-12-26), StudsOffsetWorldSpace goes along
-- the adornee's own axes, despite its name: on a part lying on its side, "up" goes sideways
function Mock.billboardAnchor(gui: any): any
	local on = gui.Adornee or gui.Parent
	local at = if on.ClassName == "Attachment" then on.WorldCFrame else on.CFrame
	return at.Position + at:VectorToWorldSpace(gui.StudsOffsetWorldSpace)
end

return Mock
