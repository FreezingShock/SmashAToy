-- Where a self-moving part is at a moment: pure math for the `anim` field of a model spec
-- (see Models/Spec). ModelLoader stores it on the part, client/ClawIdle plays it.
local PartAnim = {}

PartAnim.Tag = "PartAnim" -- on every part that moves by itself

export type Playing = { kind: string, at: Vector3, speed: number, amp: number, lift: number, phase: number }

function PartAnim.fromSpec(anim: any): Playing
	local at = anim.at or { 0, 0, 0 }
	return {
		kind = anim.kind,
		at = Vector3.new(at[1], at[2], at[3]),
		speed = anim.speed or 1,
		amp = anim.amp or 0,
		lift = anim.lift or 0,
		phase = anim.phase or 0,
	}
end

function PartAnim.write(part: BasePart, anim: any, rest: CFrame)
	local a = PartAnim.fromSpec(anim)
	part:SetAttribute("Anim", a.kind)
	part:SetAttribute("AnimAt", a.at)
	part:SetAttribute("AnimSpeed", a.speed)
	part:SetAttribute("AnimAmp", a.amp)
	part:SetAttribute("AnimLift", a.lift)
	part:SetAttribute("AnimPhase", a.phase)
	part:SetAttribute("Rest", rest)
	part:AddTag(PartAnim.Tag)
end

function PartAnim.read(part: BasePart): (Playing?, CFrame?)
	local kind = part:GetAttribute("Anim")
	if not kind then
		return nil, nil
	end
	return {
		kind = kind,
		at = part:GetAttribute("AnimAt"),
		speed = part:GetAttribute("AnimSpeed"),
		amp = part:GetAttribute("AnimAmp"),
		lift = part:GetAttribute("AnimLift"),
		phase = part:GetAttribute("AnimPhase"),
	}, part:GetAttribute("Rest")
end

-- the part's place in its model's space at time t; `rest` is where it was drawn
function PartAnim.frame(a: Playing, t: number, rest: CFrame): CFrame
	local wave = math.sin(t * a.speed + a.phase * math.pi * 2)
	if a.kind == "spin" or a.kind == "roll" then
		-- speed is degrees per second here, so the drift has its own pace
		wave = math.sin(t * 1.7 + a.phase * math.pi * 2)
		local turn = math.rad(a.speed * t)
		local pivot = CFrame.new(a.at)
		return CFrame.new(0, a.lift * wave, 0) * pivot * CFrame.Angles(0, if a.kind == "spin" then turn else 0, if a.kind == "roll" then turn else 0) * pivot:Inverse() * rest
	elseif a.kind == "sway" then
		local pivot = CFrame.new(a.at)
		return CFrame.new(0, a.lift * wave, 0) * pivot * CFrame.Angles(0, 0, math.rad(a.amp * wave)) * pivot:Inverse() * rest
	elseif a.kind == "hand" then
		-- a clock hand: `speed` seconds a turn, clockwise from the front, stepping each second
		local pivot = CFrame.new(a.at)
		return pivot * CFrame.Angles(0, 0, -math.floor(t) % a.speed / a.speed * math.pi * 2) * pivot:Inverse() * rest
	elseif a.kind == "bob" then
		return CFrame.new(0, a.lift * wave, 0) * rest
	end
	return rest
end

-- how bright a blinking light is, 0 to 1
function PartAnim.glow(a: Playing, t: number): number
	return 0.5 + 0.5 * math.cos((t * a.speed + a.phase) * math.pi * 2)
end

return PartAnim
