--!strict
-- Pure: who gets the WELCOME BACK card when they join (server/Away), and what it calls new since the
-- player's last visit, from the changelog. A save keeps the newest version it was told about (`seenVersion`).
local ChangelogData = require(script.Parent.ChangelogData)

local Welcome = {}

Welcome.After = 3 * 3600 -- seconds away that bring the card to someone whose crew made nothing
Welcome.Wait = 600 -- seconds the crew's coins wait for COLLECT before they are paid anyway
Welcome.Lines = 3 -- of what is new

export type Release = { version: string, major: number, name: string, icon: string, changes: { { string } } }
export type Line = { icon: string, text: string }

Welcome.Version = (ChangelogData :: any)[1].version :: string

local function parts(version: string): (number, number)
	local major, patch = string.match(version, "^0%.(%d+)%.(%d+)$")
	return tonumber(major) or -1, tonumber(patch) or -1
end

local function newer(version: string, than: string): boolean
	local major, patch = parts(version)
	local oldMajor, oldPatch = parts(than)
	return major > oldMajor or (major == oldMajor and patch > oldPatch)
end

-- is anything newer than what this save was told about?
function Welcome.unseen(seen: string, list: { Release }?): boolean
	return newer(((list or ChangelogData :: any) :: { Release })[1].version, seen)
end

-- What to show as new, newest first: the big updates since `seen` by name, or the single changes when there
-- was none. A save from before this was kept ("") is shown the newest update alone.
function Welcome.news(seen: string, list: { Release }?): { Line }
	local releases = (list or ChangelogData :: any) :: { Release }
	local lines: { Line } = {}
	if not Welcome.unseen(seen, releases) then
		return lines
	end
	local major = parts(seen)
	if seen == "" then
		major = releases[1].major - 1
	end
	for _, release in releases do
		if release.major > major and #lines < Welcome.Lines then
			table.insert(lines, { icon = release.icon, text = release.name })
		end
	end
	if #lines == 0 then
		for _, change in releases[1].changes do
			if newer(change[1], seen) and #lines < Welcome.Lines then
				table.insert(lines, { icon = releases[1].icon, text = change[2] })
			end
		end
	end
	return lines
end

-- `seconds` away, `coins` the crew made, `played`: they have sold or won something before
function Welcome.due(seconds: number, coins: number, seen: string, played: boolean, showAt: number): boolean
	if not played then
		return false
	end
	return seconds >= Welcome.After or (seconds >= showAt and (coins > 0 or Welcome.unseen(seen)))
end

return Welcome
