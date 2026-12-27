-- Sends the funnel steps (shared/FunnelSteps) to Roblox's analytics. Roblox only takes them from the
-- published game, so Studio prints each one instead. How far a player got is in their save
-- (data.funnel), so a step is sent once, ever, and a rebirth does not send it again.
local AnalyticsService = game:GetService("AnalyticsService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local FunnelSteps = require(Shared.FunnelSteps)
local Rules = require(Shared.Rules)

local EVERY = 1 -- seconds between looks
local SHOP_AGAIN = 10 -- seconds before opening the shop counts as another visit

local STUDIO = RunService:IsStudio()

local Funnels = {}

local warned = false

local function send(log: () -> (), text: string)
	if STUDIO then
		print(`[Funnel] {text}`)
	end
	local ok, problem = pcall(log)
	if not ok and not warned then
		warned = true -- once: a counting problem must never spam, and never stops the game
		warn(`[Funnel] not sent: {problem}`)
	end
end

local function record(data: any): any
	local saved = data.funnel
	if type(saved.at) ~= "table" then
		saved.at = {}
	end
	if type(saved.marks) ~= "table" then
		saved.marks = {}
	end
	return saved
end

-- one step further down a funnel at most, so a player with a long history is not sent all at once
local function advance(session: any, funnel: FunnelSteps.Funnel, onboarding: boolean)
	local saved = record(session.data)
	local at = tonumber(saved.at[funnel.name]) or 0
	local step = funnel.steps[at + 1]
	if not step or not step.done(session.data, saved.marks) then
		return
	end
	saved.at[funnel.name] = at + 1
	local player, number = session.player, at + 1
	send(function()
		if onboarding then
			AnalyticsService:LogOnboardingFunnelStepEvent(player, number, step.name)
		else
			AnalyticsService:LogFunnelStepEvent(player, funnel.name, nil, number, step.name)
		end
	end, `{funnel.name} {number} "{step.name}"`)
end

-- On joining, before the free toy is given: only someone who has never played starts the onboarding.
function Funnels.join(session: any)
	if Rules.neverPlayed(session.data) then
		session.data.funnel.new = true
	end
end

-- from the server's tick
function Funnels.step(session: any, dt: number)
	session.funnelClock = (session.funnelClock or EVERY) + dt
	if session.funnelClock < EVERY or session.closing then
		return
	end
	session.funnelClock = 0
	if session.data.funnel.new then
		advance(session, FunnelSteps.Onboarding, true)
	end
	for _, funnel in FunnelSteps.Milestones do
		advance(session, funnel, false)
	end
end

-- what the save does not otherwise say
function Funnels.played(session: any)
	record(session.data).marks.played = true
end

function Funnels.hit(session: any)
	record(session.data).marks.hit = true
end

function Funnels.broke(session: any)
	local marks = record(session.data).marks
	marks.broken = math.min((tonumber(marks.broken) or 0) + 1, 2) -- no funnel asks past the second
end

-- The Robux shop. Every visit is its own go down the funnel, so it has an id of its own.
local function shopStep(session: any, number: number)
	local visit = session.funnelShop
	if not visit or visit.at >= number then
		return
	end
	visit.at = number
	local player, name, id = session.player, FunnelSteps.Shop.name, visit.id
	local step = FunnelSteps.Shop.steps[number]
	send(function()
		AnalyticsService:LogFunnelStepEvent(player, name, id, number, step)
	end, `{name} {number} "{step}"`)
end

-- what the screen says it is doing in the shop: "open", "item" or "buy"; anything else is ignored
function Funnels.shop(session: any, what: any)
	if what == "open" then
		local visit, now = session.funnelShop, os.clock()
		if not visit or now - visit.opened >= SHOP_AGAIN then
			session.funnelShop = { id = HttpService:GenerateGUID(false), at = 0, opened = now }
			shopStep(session, 1)
		end
	elseif what == "item" then
		shopStep(session, 2)
	elseif what == "buy" then
		shopStep(session, 3)
	end
end

-- Roblox confirmed a purchase. One made outside the shop (a pop-up deal) is not part of a visit.
function Funnels.bought(session: any)
	local visit = session.funnelShop
	if visit and visit.at == 3 then
		shopStep(session, 4)
	end
end

return Funnels
