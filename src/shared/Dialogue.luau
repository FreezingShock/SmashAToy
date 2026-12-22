-- Every conversation in the game. A tree is a set of nodes; a node is what the character says and
-- up to three answers. The server picks the lines and runs the actions (server/Npcs.luau); the
-- client only draws them. Pure data and functions, so tests can walk every branch.
--
-- A choice: { label, icon, to = node, action = name, hint = fn(ctx), when = fn(ctx) }
--   icon is the kind of answer (see client/Talk.luau): sell, upgrades, tools, bags, claw, book, room,
--   ask, story, tip, back, bye
--   no `to` means the conversation ends; an action runs before moving to `to`
--
-- ctx: { name, coins, bag (coins the parts would sell for), voxels, won (different toys won),
--        toys (toys in the game), bonus (percent) }
local Dialogue = {}

export type Context = {
	name: string,
	coins: number,
	bag: number,
	voxels: number,
	won: number,
	toys: number,
	bonus: number,
}

local function worth(c: Context): string
	return `+{c.bag} coins`
end
local function hasParts(c: Context): boolean
	return c.bag > 0
end
local function empty(c: Context): boolean
	return c.bag <= 0
end

local BYE = { label = "See you!", icon = "bye" }
local function back(to: string?)
	return { label = "Something else", icon = "back", to = to or "hello" }
end

local function buyer(hello: (Context) -> string, pitch: string, thanks: string, extra: any, more: any)
	return {
		hello = {
			text = hello,
			choices = {
				{ label = "Sell everything", icon = "sell", action = "sell", to = "sold", hint = worth, when = hasParts },
				{ label = "How do I get parts?", icon = "ask", to = "how", when = empty },
				extra,
				BYE,
			},
		},
		sold = {
			text = thanks,
			choices = { { label = "Upgrade my gear", icon = "upgrades", action = "openUpgrades" }, back(), BYE },
		},
		how = { text = pitch, choices = { back(), BYE } },
		more = more,
	}
end

Dialogue.Trees = {
	penny = buyer(
		function(c)
			if c.bag > 0 then
				return `Ooh, that bag is jingling! I'll give you {c.bag} coins for the lot.`
			end
			return `Hi {c.name}! My scales are empty. Bring me toy parts and I'll pay up.`
		end,
		"Win a toy at your claw machine, smash it on the pad, then walk over the pieces. They hop straight into your bag.",
		"Pleasure doing business! Every new toy you win makes me pay a bit more.",
		{ label = "What sells best?", icon = "tip", to = "more" },
		{
			text = function(c: Context)
				return `Rarer toys, and the glowing Core inside each one. Your new-toy bonus is +{c.bonus}% right now.`
			end,
			choices = { back(), BYE },
		}
	),
	rusty = buyer(
		function(c)
			if c.bag > 0 then
				return `Scrap for coin, coin for scrap. That's {c.bag} coins in your bag. Deal?`
			end
			return "Nothing in the bag? Can't buy air. Tried it once. Terrible margins."
		end,
		"Smash something! Every chunk on the floor is money. Your room has a claw machine and a smash pad, go use 'em.",
		"Ha! Lovely junk. Come back when you've broken something else.",
		{ label = "Who are you?", icon = "story", to = "more" },
		{
			text = "Rusty. I rebuild toys out of what you sell me. Badly. Want to see a duck with three wheels?",
			choices = { back(), BYE },
		}
	),
	keeper_tools = {
		hello = {
			text = "Hammer's fine. Nunchucks are finer. And the nuke... well, you'll see.",
			choices = {
				{ label = "Show me the tools", icon = "tools", action = "openTools" },
				{ label = "Which should I get?", icon = "tip", to = "tip" },
				BYE,
			},
		},
		tip = {
			text = "Buy the next one you can afford. Bigger tools break more per hit, so the parts pile up faster.",
			choices = { { label = "Show me the tools", icon = "tools", action = "openTools" }, back(), BYE },
		},
	},
	keeper_bags = {
		hello = {
			text = "A smasher is only as good as their bag! Want to hold more before you have to sell?",
			choices = {
				{ label = "Show me the bags", icon = "bags", action = "openBags" },
				{ label = "Why a bigger bag?", icon = "ask", to = "why" },
				BYE,
			},
		},
		why = {
			text = "Fewer trips to the counter, more time smashing. Rare toys drop a LOT of parts.",
			choices = { { label = "Show me the bags", icon = "bags", action = "openBags" }, back(), BYE },
		},
	},
	pip = {
		hello = {
			text = function(c: Context)
				if c.won == 0 then
					return `New here, {c.name}? I'm Pip! Win toys, smash toys, sell the bits. That's the whole job.`
				end
				return `{c.name}! You've won {c.won} of {c.toys} toys. What can I do for you?`
			end,
			choices = {
				{ label = "Take me to my room", icon = "room", action = "goRoom" },
				{ label = "How does it work?", icon = "ask", to = "how" },
				BYE,
			},
		},
		how = {
			text = "One: play the claw and stop the needle in the gold. Two: smash the toy. Three: sell the parts and upgrade.",
			choices = {
				{ label = "Any claw tips?", icon = "tip", to = "tips" },
				back(),
				BYE,
			},
		},
		tips = {
			text = "Line up over the toy you want, then watch the bar, not the claw. Perfect stops mean more coins per part.",
			choices = { { label = "Take me to my room", icon = "room", action = "goRoom" }, back(), BYE },
		},
	},
	nova = {
		hello = {
			text = function(c: Context)
				return `Fascinating! Your book holds {c.won} of {c.toys} toys. Each new one raises every sale.`
			end,
			choices = {
				{ label = "Open my book", icon = "book", action = "openBook" },
				{ label = "Tell me about rarities", icon = "story", to = "rarity" },
				BYE,
			},
		},
		rarity = {
			text = "Seven of them: Common, Uncommon, Rare, Epic, Legendary, Mythic and Divine. The statue behind me is Divine.",
			choices = {
				{ label = "How do I unlock more?", icon = "ask", to = "unlock" },
				back(),
				BYE,
			},
		},
		unlock = {
			text = "Use the sign beside your claw machine. Three upgrades take you to the next rarity, and every stage makes your toys worth more.",
			choices = { { label = "Open my book", icon = "book", action = "openBook" }, back(), BYE },
		},
	},
	gus = {
		hello = {
			text = "Sit, sit. In my day we smashed toys with our bare hands. Uphill. Both ways.",
			choices = {
				{ label = "Tell me a story", icon = "story", to = "story" },
				{ label = "Any advice?", icon = "tip", to = "advice" },
				BYE,
			},
		},
		story = {
			text = "I once cracked a Divine toy in one swing. Blinked, and missed the whole thing. Never blink.",
			choices = { { label = "No way!", icon = "ask", to = "noway" }, back(), BYE },
		},
		noway = {
			text = "Way. Ask the statue. She won't deny it.",
			choices = { back(), BYE },
		},
		advice = {
			text = "Grab the Core. A fifth of a toy's worth is in that one little cube.",
			choices = { back(), BYE },
		},
	},
}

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
