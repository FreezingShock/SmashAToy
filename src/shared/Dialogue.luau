-- Every conversation in the game. A tree is a set of nodes; a node is what the character says, up to
-- three answers and, if it wants one, a camera angle. The server picks the lines and runs the actions
-- (server/Npcs.luau); the client only draws them. Pure data and functions, so tests can walk every branch.
--
-- A node: { text = string or fn(ctx), choices = { ... }, shot = name in shared/TalkShot.luau }
--   Keep a line to MaxText letters: two lines on a phone. One idea a line, the useful part first.
--   *Stars* light up a word or number, one or two a line.
--
-- A choice: { label, icon, to = node, action = name, face = color, hint = fn(ctx), when = fn(ctx) }
--   icon is any name in the icon set (docs/reference/icons.md): show the thing the answer is about
--   face is a button color in Theme.Faces; talk is violet and going back is grey unless it says otherwise
--   no `to` means the conversation ends; an action runs before moving to `to`
--   Leaving is always on screen (client/Talk.luau), so no tree needs a goodbye answer.
--
-- ctx: { name, coins, bag (coins the parts would sell for), voxels, won (different toys won),
--        toys (toys in the game), bonus (percent) }
local Dialogue = {}

Dialogue.MaxText = 90
Dialogue.MaxLabel = 19

export type Context = {
	name: string,
	coins: number,
	bag: number,
	voxels: number,
	won: number,
	toys: number,
	bonus: number,
}

-- 12345 as 12,345
local function number(n: number): string
	local text = tostring(math.floor(n + 0.5))
	while true do
		local replaced, count = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
		text = replaced
		if count == 0 then
			return text
		end
	end
end

local function worth(c: Context): string
	return "+" .. number(c.bag)
end
local function hasParts(c: Context): boolean
	return c.bag > 0
end
local function empty(c: Context): boolean
	return c.bag <= 0
end

local function back(to: string?)
	return { label = "Back", icon = "back", face = "grey", to = to or "hello" }
end
local function sell()
	return { label = "Sell it all", icon = "coins", face = "yellow", action = "sell", to = "sold", hint = worth, when = hasParts }
end
local function upgrade()
	return { label = "Upgrade my gear", icon = "up", face = "lime", action = "openUpgrades" }
end
local function goRoom()
	return { label = "Go to my Arcade", icon = "room", face = "lime", action = "goRoom" }
end
local function openBook()
	return { label = "Open my book", icon = "book", face = "lime", action = "openBook" }
end
local function openTools()
	return { label = "Show me the tools", icon = "hammer", face = "orange", action = "openTools" }
end
local function openBags()
	return { label = "Show me the bags", icon = "bag", face = "cyan", action = "openBags" }
end

Dialogue.Trees = {
	-- cheerful, counts everything
	penny = {
		hello = {
			text = function(c: Context)
				if c.bag > 0 then
					return `Ooh, I hear jingling! *{number(c.bag)} coins* for the whole bag. Deal?`
				end
				return `Hi {c.name}! Smash a toy, bring me the bits, and I'll *pay you* for every one.`
			end,
			choices = {
				sell(),
				{ label = "How do I get parts?", icon = "scrap", to = "how", when = empty },
				{ label = "What pays best?", icon = "gem", to = "best" },
			},
		},
		sold = {
			text = "Sold! *Cha-ching!* That's my favorite sound in the whole arcade.",
			shot = "wide",
			choices = { upgrade(), back() },
		},
		how = {
			text = "Win a toy at your *claw machine*, smash it on the pad, then walk over the pieces.",
			choices = { back() },
		},
		best = {
			text = function(c: Context)
				if c.bonus <= 0 then
					return "Rare toys, and the glowing *Core* inside. Every *new* toy you win raises my prices too!"
				end
				return `Rare toys, and the glowing *Core* inside. New toys raise my prices too: *+{c.bonus}%* so far.`
			end,
			shot = "close",
			choices = { back() },
		},
	},
	-- gruff, sells himself short
	rusty = {
		hello = {
			text = function(c: Context)
				if c.bag > 0 then
					return `Let's see that junk. Hm. Good junk! *{number(c.bag)} coins*, final offer.`
				end
				return "Empty bag? I bought a bag of air once. *Terrible* investment."
			end,
			choices = {
				sell(),
				{ label = "How do I get parts?", icon = "scrap", to = "how", when = empty },
				{ label = "What do you build?", icon = "blueprint", to = "build" },
			},
		},
		sold = {
			text = "Beautiful. I know a duck who needs *exactly* these parts.",
			shot = "wide",
			choices = { upgrade(), back() },
		},
		how = {
			text = "Break something! There's a *claw machine* and a smash pad in your Arcade.",
			choices = { goRoom(), back() },
		},
		build = {
			text = "New toys, out of old ones. My latest is a duck with *three wheels*. It only turns left.",
			shot = "close",
			choices = { back() },
		},
	},
	-- loves loud things
	keeper_tools = {
		hello = {
			text = "Welcome! Everything in here is *loud*, heavy, or both. What are we breaking?",
			choices = {
				openTools(),
				{ label = "Which one first?", icon = "star", to = "tip" },
			},
		},
		tip = {
			text = "The *next one* you can afford. A stronger tool breaks more every hit.",
			shot = "close",
			choices = { openTools(), back() },
		},
	},
	-- practical, a little proud
	keeper_bags = {
		hello = {
			text = "Pockets full again? A *bigger bag* means more smashing and less walking.",
			choices = {
				openBags(),
				{ label = "Do I need one?", icon = "help", to = "why" },
			},
		},
		why = {
			text = "If yours fills up before the toy is gone, *yes*. Rare toys drop a LOT of parts.",
			shot = "close",
			choices = { openBags(), back() },
		},
	},
	-- talks fast, thrilled that you came
	pip = {
		hello = {
			text = function(c: Context)
				if c.won == 0 then
					return `You're new! I'm Pip. *Win* toys, *smash* toys, sell the bits. Best job ever!`
				end
				return `{c.name}! You've won *{c.won} of {c.toys}* toys. Where to next?`
			end,
			choices = {
				goRoom(),
				{ label = "How do I play?", icon = "play", to = "how" },
				{ label = "Any claw tips?", icon = "claw", to = "tips" },
			},
		},
		how = {
			text = "Grab a toy with the *claw*. Smash it on the *pad*. Sell the parts and upgrade!",
			choices = { goRoom(), back() },
		},
		tips = {
			text = "Cards shove the claw around. Land on the *middle* of a toy for a better price.",
			shot = "close",
			choices = { goRoom(), back() },
		},
	},
	-- a scholar of silly things
	nova = {
		hello = {
			text = function(c: Context)
				return `Your collection: *{c.won} of {c.toys}* toys. Every new one makes all your parts worth more.`
			end,
			choices = {
				openBook(),
				{ label = "What is rarest?", icon = "shard_divine", to = "rarity" },
				{ label = "How do I get rarer?", icon = "unlock", to = "unlock" },
			},
		},
		rarity = {
			text = "*Divine*, the last of seven rarities. There is a statue of one right behind me!",
			shot = "wide",
			choices = { { label = "How do I get one?", icon = "unlock", to = "unlock" }, back() },
		},
		unlock = {
			text = "Upgrade at the *sign* by your claw machine. Every third upgrade is a new rarity.",
			shot = "close",
			choices = { goRoom(), back() },
		},
	},
	-- slow, never lets the truth spoil a story
	gus = {
		hello = {
			text = "Sit, sit. In my day we smashed toys *bare-handed*. Uphill. Both ways.",
			choices = {
				{ label = "Tell me a story", icon = "trophy", to = "story" },
				{ label = "Any advice?", icon = "core", to = "advice" },
			},
		},
		story = {
			text = "I once broke a *Divine* toy in one swing. Then I sneezed and missed the whole thing.",
			shot = "close",
			choices = { { label = "No way!", icon = "star", to = "noway" }, back() },
		},
		noway = {
			text = "Way. Ask the *statue*. She was there. She never says I'm wrong.",
			shot = "wide",
			choices = { back() },
		},
		advice = {
			text = "Never leave the *Core* behind. A fifth of the toy's worth is in that one cube.",
			shot = "close",
			choices = { back() },
		},
	},
}

-- a line without its stars, as it reads on screen
function Dialogue.plain(text: string): string
	return (string.gsub(text, "%*(.-)%*", "%1"))
end

-- the camera angle of a node: its own, or the usual one
function Dialogue.shot(treeId: string, nodeId: string): string
	local node = (Dialogue.Trees :: any)[treeId][nodeId]
	return node.shot or if nodeId == "hello" then "hello" else "tell"
end

-- what `tree`'s `node` says to this player, and the answers on offer, numbered in the order shown
function Dialogue.view(treeId: string, nodeId: string, ctx: Context): (string?, { any })
	local tree = Dialogue.Trees[treeId]
	local node = tree and (tree :: any)[nodeId]
	if not node then
		return nil, {}
	end
	local text = if type(node.text) == "function" then node.text(ctx) else node.text
	local choices = {}
	for _, choice in node.choices do
		if not choice.when or choice.when(ctx) then
			table.insert(choices, choice)
		end
	end
	return text, choices
end

return Dialogue
