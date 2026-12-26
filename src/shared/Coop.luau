--!strict
-- Pure: smashing a toy together. How much stronger a team hits, when two hits land as one, and what
-- a helper takes home. Numbers: Config.Coop. Who may help whom is decided in server/Coop.luau.
local Config = require(script.Parent.Config)

local C = Config.Coop

local Coop = {}

export type Team = {
	hits: { [any]: { at: number, voxels: number } }, -- by player: their last hit and all they took off
	last: { who: any, at: number }?,
	joined: number, -- when the last team hit landed
}

function Coop.new(): Team
	return { hits = {}, last = nil, joined = -math.huge }
end

-- how many players are smashing this toy right now
function Coop.smashers(team: Team?, now: number): number
	local n = 0
	for _, hit in if team then team.hits else {} do
		if now - hit.at <= C.Active then
			n += 1
		end
	end
	return n
end

-- what every hit is multiplied by with that many smashing at once
function Coop.boost(smashers: number): number
	return 1 + math.min(C.MaxBoost, C.Boost * math.max(0, smashers - 1))
end

-- A hit is landing. Returns what it is multiplied by, and whether it makes a team hit: two players'
-- hits landing together.
function Coop.land(team: Team, who: any, now: number): (number, boolean)
	local mine = team.hits[who]
	if mine then
		mine.at = now
	else
		team.hits[who] = { at = now, voxels = 0 }
	end
	local last = team.last
	local together = last ~= nil and last.who ~= who and now - last.at <= C.Together and now - team.joined >= C.Again
	if together then
		team.joined = now
	end
	team.last = { who = who, at = now }
	return Coop.boost(Coop.smashers(team, now)) * (if together then C.TeamHit else 1), together
end

-- what that hit took off
function Coop.took(team: Team, who: any, voxels: number)
	team.hits[who].voxels += voxels
end

-- each player's part of the smashing, adding up to 1
function Coop.shares(team: Team?): { [any]: number }
	local all, out = 0, {}
	for _, hit in if team then team.hits else {} do
		all += hit.voxels
	end
	for who, hit in if team then team.hits else {} do
		if hit.voxels > 0 then
			out[who] = hit.voxels / all
		end
	end
	return out
end

-- What a helper's own parts are worth beside the owner's, and how much bag space they take. They are
-- extra: the owner loses nothing. A toy far above the helper's own machines pays like the best they
-- could almost win, so nobody skips the climb by visiting a rich friend.
function Coop.cut(economy: any, toyTier: number, helperTier: number): (number, number)
	local tiers = economy.ToyTiers
	local toy, most = economy.toy(toyTier), tiers[math.clamp(helperTier + C.TiersAbove, 1, #tiers)]
	return C.Share * math.min(1, most.value / toy.value), C.Share * math.min(1, most.voxels / toy.voxels)
end

-- who helped, for the owner's banner: "Mia 38%, Leo 12%"
function Coop.names(list: { { name: string, share: number } }): string
	table.sort(list, function(a, b)
		return a.share > b.share
	end)
	local words = {}
	for i = 1, math.min(#list, 2) do
		table.insert(words, `{list[i].name} {math.max(1, math.floor(list[i].share * 100 + 0.5))}%`)
	end
	return table.concat(words, ", ") .. (if #list > 2 then ` and {#list - 2} more` else "")
end

return Coop
