-- The blow that finishes a toy. For a player's first smash, a Rare toy or better and a Huge or Colossal
-- one (a Keeper excepted): the screen slows down, the fight camera cuts to the burst and then to the drops, black bars close
-- in, and every drop stands in a column of its own light. For any other toy, a catch in the drops and a
-- flash of the columns, with nothing held up.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatShot = require(Shared:WaitForChild("CombatShot"))
local Config = require(Shared:WaitForChild("Config"))
local FrameCost = require(Shared:WaitForChild("FrameCost"))

local Anim = require(script.Parent.Anim)
local CombatCam = require(script.Parent.CombatCam)
local Fx = require(script.Parent.Fx)
local Particles = require(script.Parent.Particles)
local PileGlow = require(script.Parent.PileGlow)
local SlowMo = require(script.Parent.SlowMo)

local FinalSmash = {}

local NEAR = 70 -- studs: from further off the break is not watched
local OWN = 12 -- seconds since the player's last attack; a toy a worker finishes alone is no scene
local SHINE, FLASH = 3.5, 0.9 -- seconds the drops stay lit: the whole scene, and the short one
local RARE = Config.Rarity.Rare.tier
local BIG = { huge = true, colossal = true }
local BAR, SLIDE = 0.085, 0.18 -- of the screen's height, and seconds to close in

local running: RBXScriptConnection? = nil
local ends = 0
local screen: ScreenGui? = nil
local bars: { Frame } = {}

local function letterbox()
	local home = Players.LocalPlayer:FindFirstChild("PlayerGui")
	if home and (not screen or not screen.Parent) then
		local gui = Instance.new("ScreenGui")
		gui.Name = "FinalSmash"
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true
		gui.DisplayOrder = -1 -- the health bar and the pop-ups stay readable over the bars
		gui.Parent = home
		screen, bars = gui, {}
		for i = 0, 1 do
			local bar = Instance.new("Frame")
			bar.Name = "Bar"
			bar.BorderSizePixel, bar.BackgroundColor3 = 0, Color3.new()
			bar.AnchorPoint, bar.Position = Vector2.new(0, i), UDim2.fromScale(0, i)
			bar.Size = UDim2.fromScale(1, 0)
			bar.Parent = gui
			table.insert(bars, bar)
		end
	end
end

local function close(share: number)
	for _, bar in bars do
		bar.Size = UDim2.fromScale(1, BAR * share)
		bar.Visible = share > 0
	end
end

local function finish()
	if running then
		running:Disconnect()
		running = nil
	end
	SlowMo.stop()
	Particles.pace(1)
	close(0)
end

-- whether the toy of a "core" message gets the whole scene
function FinalSmash.worth(data: any): boolean
	if data.keeper then
		return false -- it rebuilds and is smashed over and over
	end
	local rarity = (Config.Rarity :: any)[data.rarity]
	return data.first == true or BIG[data.size] == true or rarity ~= nil and rarity.tier >= RARE
end

-- `data` is the "core" message. False when there is nothing to show.
function FinalSmash.play(data: any): boolean
	local position: Vector3 = data.position
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or (root.Position - position).Magnitude > NEAR or CombatCam.quiet() > OWN then
		return false
	end
	finish()
	local full = FinalSmash.worth(data)
	SlowMo.start(not full)
	if not full then
		PileGlow.blaze(FLASH, 0)
		running = RunService.RenderStepped:Connect(FrameCost.wrap("finalSmash", function()
			Particles.pace(SlowMo.rate())
			if SlowMo.rate() >= 1 then
				finish()
			end
		end))
		return true
	end
	PileGlow.blaze(SHINE)
	Fx.play("core", 0.45) -- a deep boom that goes with the slow motion
	local filmed = CombatCam.final(position)
	if filmed then
		letterbox()
	end
	local began = os.clock()
	ends = began + CombatShot.Plans.final.stay
	running = RunService.RenderStepped:Connect(FrameCost.wrap("finalSmash", function()
		local now = os.clock()
		Particles.pace(SlowMo.rate())
		if filmed then
			local edge = math.min(1, (now - began) / SLIDE, math.max(0, ends - now) / SLIDE)
			-- they open early if the player walks off or the camera is taken away
			close(if CombatCam.playing() == "final" then edge else 0)
			filmed = not Anim.reduced()
		end
		if now >= ends then
			finish()
		end
	end))
	return true
end

FinalSmash.stop = finish

return FinalSmash
