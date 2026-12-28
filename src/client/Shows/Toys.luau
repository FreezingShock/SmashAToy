-- The toys standing in another player's machine, on this screen only: on show while nobody plays, and moved about by
-- a play (the other modules here). They go without labels and glows: a machine full of them is a lot of parts already.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ClawRules = require(Shared:WaitForChild("Claw"))
local Config = require(Shared:WaitForChild("Config"))
local Drop = require(Shared:WaitForChild("Drop"))
local Economy = require(Shared:WaitForChild("Economy"))
local Rarity = require(Shared:WaitForChild("Rarity"))

local Client = script.Parent.Parent
local CannonRig = require(Client.CannonRig)
local DropRig = require(Client.DropRig)
local ToyModel = require(Client.ToyModel)

local Toys = {}
Toys.__index = Toys

local BASE = { claw = 1.9, drop = 1.5, cannon = 1.4 } -- the lit plate under a toy rarer than its machine

local function scaleOf(machine: string, toy: any): number
	if machine == "claw" then
		return ClawRules.shape(Config.Claw, ToyModel.data(toy.id), toy.size).scale
	end
	return (Drop.size(if machine == "drop" then Config.Drop else Config.Cannon, ToyModel.data(toy.id), toy.size))
end

function Toys.new(parent: Instance, machine: string, origin: CFrame): any
	local folder = Instance.new("Folder")
	folder.Name = "OthersToys"
	folder.Parent = parent
	return setmetatable({ folder = folder, machine = machine, origin = origin, want = {}, slots = {}, tier = 1, parts = {}, frames = {} }, Toys)
end

-- what stands there from now on; the models follow a few at a time (`step`)
function Toys.put(self: any, want: { any }, tier: number?)
	self.want, self.tier = want, tier or self.tier
end

-- where toy `index` stands, `seconds` into a cannon's round
function Toys.at(self: any, index: number, seconds: number?, rules: any?): CFrame
	local toy = self.want[index]
	if self.machine == "claw" then
		return self.origin * CFrame.new(toy.x, Config.Claw.Floor + 0.07, toy.z) * CFrame.Angles(0, math.rad(toy.yaw or 0), 0)
	elseif self.machine == "drop" then
		return self.origin * CFrame.new(DropRig.cupX(index), Config.Drop.Floor, Config.Drop.Deep)
	end
	return CannonRig.standing(self.origin, toy, seconds or 0, rules)
end

local function same(a: any, b: any): boolean
	return a.id == b.id and a.trait == b.trait and a.size == b.size
end

-- toy `index`, built now if it was not yet
function Toys.model(self: any, index: number): any
	local toy, slot = self.want[index], self.slots[index]
	if slot and slot.toy ~= toy then
		if same(slot.toy, toy) then
			slot.toy = toy
			slot.model:move(self:at(index))
		else
			slot.model:destroy()
			slot = nil
		end
	end
	if not slot then
		slot = { toy = toy, model = ToyModel.new(self.folder, toy.id, scaleOf(self.machine, toy), self:at(index), toy.trait, toy.size, nil, nil, true) }
		local rarity = toy.rarity or self.tier
		if rarity > self.tier then
			local trim = Rarity.Info[Economy.toy(rarity).rarity].trim
			slot.model:base(Color3.fromRGB(trim[1], trim[2], trim[3]), BASE[self.machine])
		end
		self.slots[index] = slot
	end
	return slot.model
end

-- toy `index` has become `toy`, and `model` is already what that looks like (client/ClawHeld)
function Toys.became(self: any, index: number, toy: any, model: any)
	self.want = table.clone(self.want)
	self.want[index] = toy
	self.slots[index] = { toy = toy, model = model }
end

-- builds or swaps at most `limit` toys; true once all of them are right
function Toys.step(self: any, limit: number): boolean
	for index = #self.want + 1, #self.slots do
		self.slots[index].model:destroy()
		self.slots[index] = nil
	end
	for index, toy in self.want do
		local slot = self.slots[index]
		if not slot or slot.toy ~= toy then
			if limit <= 0 then
				return false
			end
			limit -= 1
			self:model(index)
		end
	end
	return true
end

-- a cannon's rows on their way round, all in one move. `except` is the toy that has been hit
function Toys.slide(self: any, seconds: number, rules: any?, except: { [number]: boolean })
	local n = 0
	for index, slot in self.slots do
		if slot.toy == self.want[index] and not except[index] then
			local hop = math.abs(math.sin(seconds * 5 + index * 1.7)) * 0.07
			n = slot.model:gather(self:at(index, seconds, rules) * CFrame.new(0, hop, 0), self.parts, self.frames, n)
		end
	end
	for i = #self.parts, n + 1, -1 do
		self.parts[i], self.frames[i] = nil, nil
	end
	if n > 0 then
		Workspace:BulkMoveTo(self.parts, self.frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- a toy that has been won is not in the machine any more
function Toys.take(self: any, index: number)
	local slot = self.slots[index]
	if slot then
		slot.model:destroy()
		self.slots[index] = nil
	end
end

function Toys.show(self: any, on: boolean)
	self.folder.Parent = if on then Workspace else nil
end

function Toys.destroy(self: any)
	self.folder:Destroy()
	table.clear(self.slots)
end

return Toys
