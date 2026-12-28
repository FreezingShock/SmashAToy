-- The owner's admin commands: `/coins 5k` in the chat, or the panel that "/" and Enter opens.
--
-- One account may use them (Owner.luau). That is asked here on the server when a message comes in, and again
-- right before a command runs; nothing a client sends has a say in it. Anyone else's message is dropped
-- without an answer. The panel's code and the list of commands go to the owner's own PlayerGui, which no
-- other player receives, but nothing depends on that: with the panel's code in hand they still could not
-- run a thing. There is one way in, `Admin.handlers.admin`, so there is one lock to look after.
local Players = game:GetService("Players")
local TextChatService = game:GetService("TextChatService")

local Server = script.Parent.Parent
local AdminCommands = require(Server.AdminCommands)
local Numbers = require(game:GetService("ReplicatedStorage").Shared.Numbers)
local ChatGuard = require(Server.ChatGuard)
local Owner = require(Server.Owner)
local Sessions = require(Server.Sessions)

type Session = Sessions.Session
type Command = AdminCommands.Command
type Arg = AdminCommands.Arg

local Admin = {}

local KIT = "OwnerKit"
local LONGEST = 500 -- letters in one line
local SURE = 15 -- seconds to repeat a dangerous command in
local TELL = 4 -- how many players are answered for one by one

local private: { [number]: boolean } = {} -- the owner's adminchat, by UserId
local asked: { key: string, at: number }? = nil -- the dangerous command waiting for a second yes

-- reading a line ------------------------------------------------------------------------------

local function plain(text: string): string
	return (string.gsub(string.lower(text), "[^%w]", ""))
end

-- the letters amounts are shown with can be typed back: /setcoins 5qd
local UNITS: { [string]: number } = {}
for i, suffix in Numbers.Suffixes do
	UNITS[string.lower(suffix)] = 1000 ^ i
end
local function numberIn(word: string): number?
	local digits, unit = string.match(string.lower(string.gsub(word, ",", "")), "^([+-]?%d*%.?%d+)(%a*)$")
	local value = digits and tonumber(digits)
	if not value or (unit ~= "" and not UNITS[unit]) then
		return nil
	end
	value *= UNITS[unit] or 1
	return if value == value and math.abs(value) < math.huge then value else nil
end

-- what `words` mean from `at` on: the option, how many words it took, or why not
local function optionIn(arg: Arg, words: { string }, at: number): (string?, number, string?)
	local options = arg.options :: { AdminCommands.Option }
	-- whole names first, the longest that fits: "size huge" and "Pirate Ship" are both fine
	for count = math.min(5, #words - at + 1), 1, -1 do
		local text = plain(table.concat(words, "", at, at + count - 1))
		for _, option in options do
			if text ~= "" and (text == plain(option.id) or text == plain(option.name)) then
				return option.id, count
			end
		end
	end
	local text = plain(words[at])
	for _, anywhere in { false, true } do
		local found = {}
		for _, option in options do
			local start = if text == "" then nil else string.find(plain(option.name), text, 1, true)
			if start and (anywhere or start == 1) then
				table.insert(found, option)
			end
		end
		if #found == 1 then
			return found[1].id, 1
		elseif #found > 1 then
			local names = {}
			for i = 1, math.min(#found, 6) do
				names[i] = found[i].name
			end
			return nil, 0, `Which {arg.name}: {table.concat(names, ", ")}{if #found > 6 then "..." else "?"}`
		end
	end
	return nil, 0, `There is no {arg.name} called "{words[at]}".`
end

-- the values of a command from the words after its name and target
local function valuesIn(command: Command, words: { string }, at: number): ({ any }?, string?)
	local values = {}
	for i, arg in command.args do
		local word = words[at]
		if word == nil then
			if arg.need then
				return nil, `/{command.name} needs a {arg.name}.`
			end
			values[i] = arg.default
		elseif arg.kind == "number" then
			local value = numberIn(word)
			if value then
				values[i] = math.clamp(if arg.whole then math.round(value) else value, arg.min :: number, arg.max :: number)
				at += 1
			elseif arg.need or i == #command.args then
				return nil, `"{word}" is not a number.`
			else
				values[i] = arg.default -- left out: "ban bob spamming"
			end
		elseif arg.kind == "option" then
			local id, count, why = optionIn(arg, words, at)
			if id then
				values[i] = id
				at += count
			elseif arg.need or i == #command.args then
				return nil, why
			end -- else it was left out, and the word may be the next one's
		else
			values[i] = table.concat(words, " ", at)
			at = #words + 1
		end
	end
	if words[at] then
		return nil, `I don't know what "{words[at]}" means there.`
	end
	return values
end

-- who a word names, among the players here
local function playersIn(word: string, me: Player): ({ Player }?, string?)
	local text = string.lower(word)
	if text == "me" then
		return { me }
	elseif text == "all" or text == "everyone" then
		return Players:GetPlayers()
	elseif text == "others" then
		local out = {}
		for _, player in Players:GetPlayers() do
			if player ~= me then
				table.insert(out, player)
			end
		end
		return if #out > 0 then out else nil, "Nobody else is here."
	end
	local id = tonumber(string.match(text, "^#(%d+)$"))
	if id then
		local player = Players:GetPlayerByUserId(id)
		return if player then { player } else nil, `Nobody here has the id {id}.`
	end
	text = string.gsub(text, "^@", "")
	if text == "" then
		return nil, "Name a player."
	end
	for _, player in Players:GetPlayers() do
		if string.lower(player.Name) == text then
			return { player }
		end
	end
	-- the start of a username or display name is enough while only one player fits
	local found, names = {}, {}
	for _, player in Players:GetPlayers() do
		if string.sub(string.lower(player.Name), 1, #text) == text or string.sub(string.lower(player.DisplayName), 1, #text) == text then
			table.insert(found, player)
			table.insert(names, player.Name)
		end
	end
	if #found == 1 then
		return found
	end
	return nil, if #found > 1 then `Which one: {table.concat(names, ", ")}?` else `Nobody here is called "{word}".`
end

-- an account, here or not: { id, name }. Yields. Only a whole name or an id will do for someone who is away.
local function accountIn(word: string, me: Player): ({ any }?, string?)
	local here, why = playersIn(word, me)
	if here then
		local out = {}
		for _, player in here do
			table.insert(out, { id = player.UserId, name = player.Name })
		end
		return out
	end
	local id = tonumber(string.match(word, "^#(%d+)$"))
	local name: string? = nil
	if string.find(why :: string, "^Which") then
		return nil, why
	end
	pcall(function()
		if id then
			name = Players:GetNameFromUserIdAsync(id)
		else
			id = Players:GetUserIdFromNameAsync((string.gsub(word, "^@", "")))
			name = id and Players:GetNameFromUserIdAsync(id)
		end
	end)
	if not id or not name then
		return nil, `Roblox knows no account "{word}".`
	end
	return { { id = id, name = name } }
end

type Order = { command: Command, targets: { any }, values: { any } }

-- Yields when it has to look up an account.
local function read(line: string, me: Player): (Order?, string?)
	local words = string.split((string.gsub(string.gsub(line, "^%s*/?%s*", ""), "%s+", " ")), " ")
	if words[#words] == "" then
		table.remove(words)
	end
	local name = words[1]
	if not name then
		return nil, "Type a command. /help lists them."
	end
	local command = AdminCommands.get(name)
	if not command then
		return nil, `There is no /{name}. /help lists them all.`
	end
	local who, word = command.who, words[2]
	if who == nil then
		local values, why = valuesIn(command, words, 2)
		return if values then { command = command, targets = { me }, values = values } else nil, why
	end
	if who == "me" then
		-- "/coins 5k" is for the owner; anything that does not read that way starts with a name
		local values, why = valuesIn(command, words, 2)
		if values then
			return { command = command, targets = { me }, values = values }
		end
		if not word or not playersIn(word, me) then
			local _, nobody = playersIn(word or "me", me)
			local named = word and (string.find(word, "^[@#]") or #command.args == 0 or command.args[1].kind == "number")
			return nil, if named and nobody then nobody else why
		end
	elseif not word then
		return nil, `/{command.name} needs a player's name.`
	end
	local targets, nobody
	if who == "account" then
		targets, nobody = accountIn(word, me)
	else
		targets, nobody = playersIn(word, me)
	end
	if not targets then
		return nil, nobody
	end
	-- "kick all" does not mean yourself
	if who ~= "me" and #targets > 1 then
		for i = #targets, 1, -1 do
			if targets[i] == me or (typeof(targets[i]) ~= "Instance" and targets[i].id == me.UserId) then
				table.remove(targets, i)
			end
		end
	end
	if #targets == 0 then
		return nil, "Nobody else is here."
	elseif who == "account" and Owner.isId(targets[1].id) then
		return nil, "That is you."
	end
	if command.single and #targets > 1 then
		return nil, `/{command.name} takes one player at a time.`
	end
	local values, why = valuesIn(command, words, 3)
	return if values then { command = command, targets = targets, values = values } else nil, why
end

-- running it ------------------------------------------------------------------------------------

local function reply(player: Player, payload: { [string]: any })
	if Owner.is(player) then
		Sessions.send(player, "admin", payload)
	end
end

local function nameOf(target: any): string
	return if typeof(target) == "Instance" then target.Name else target.name
end

local function help(): string
	local out = {}
	for _, group in AdminCommands.Groups do
		local names = {}
		for _, command in AdminCommands.List do
			if command.group == group.id then
				table.insert(names, "/" .. command.name)
			end
		end
		table.insert(out, `{group.name}: {table.concat(names, "  ")}`)
	end
	return `{table.concat(out, "\n")}\nPut a name, all or others after a command, like /coins all 5k. /help coins explains one. / opens the panel, /adminchat keeps your chat to you.`
end

local function helpFor(name: string): string?
	local command = AdminCommands.get((string.gsub(name, "^/", "")))
	if not command then
		return nil
	end
	local parts = { "/" .. command.name }
	if command.who then
		table.insert(parts, if command.who == "me" then "[player]" else "player")
	end
	for _, arg in command.args do
		table.insert(parts, if arg.need then arg.name else `[{arg.name}]`)
	end
	return `{table.concat(parts, " ")}\n{command.about}.`
end

-- Runs one line for the owner and says how it went. Yields.
local function run(session: Session, line: string)
	local player = session.player
	local first, about = string.match(string.lower(line), "^%s*/?%s*(%S+)%s*(%S*)")
	if first == "help" or first == "commands" or first == "?" then
		local text = if about == "" then help() else helpFor(about)
		reply(player, { text = text or `There is no /{about}.`, ok = text ~= nil, line = line })
		return
	end
	local order, why = read(line, player)
	if not order then
		reply(player, { text = why, ok = false, line = line })
		return
	end
	local command = order.command
	if command.danger then
		local ids, names = {}, {}
		for _, target in order.targets do
			table.insert(ids, tostring(if typeof(target) == "Instance" then target.UserId else target.id))
			table.insert(names, nameOf(target))
		end
		table.sort(ids)
		local parts = { command.name, table.concat(ids, ",") }
		for i = 1, #command.args do
			table.insert(parts, tostring(order.values[i]))
		end
		local key = table.concat(parts, "|")
		local waiting = asked
		asked = nil
		if not waiting or waiting.key ~= key or os.clock() - waiting.at > SURE then
			asked = { key = key, at = os.clock() }
			local whom = if not command.who then "" elseif #names > TELL then ` for {#names} players` else ` for {table.concat(names, ", ")}`
			local how = if order.values[1] == "everything" then ", with everything bought for Robux" else ""
			reply(player, { text = `{command.title}{whom}{how}? Send it again within {SURE} seconds to do it.`, ok = false, confirm = true, line = line })
			return
		end
	end

	-- the lock, once more: reading the line may have waited for Roblox
	if not Owner.is(player) or Sessions.all[player] ~= session then
		return
	end
	print(`[Admin] {command.name} for {#order.targets}`)
	local said, bad = {}, {}
	for _, target in order.targets do
		local given: any = target
		if command.who and command.who ~= "account" and not command.bare then
			given = Sessions.all[target]
		end
		if given == nil then
			table.insert(bad, `{nameOf(target)} is still loading, or just left.`)
			continue
		end
		local ok, text = pcall(command.run, given, order.values, session)
		if ok then
			table.insert(said, text)
		else
			local known = AdminCommands.why(text)
			if not known then
				warn(`[Admin] {command.name}: {text}`)
			end
			table.insert(bad, known or `{nameOf(target)}: that went wrong. The server log has the reason.`)
		end
	end
	local out = {}
	if #said > TELL then
		table.insert(out, `{command.title}: done for {#said} players.`)
	else
		table.move(said, 1, #said, 1, out)
	end
	for i = 1, math.min(#bad, TELL) do
		table.insert(out, bad[i])
	end
	if #bad > TELL then
		table.insert(out, `And {#bad - TELL} more did not work.`)
	end
	reply(player, { text = table.concat(out, "\n"), ok = #bad == 0, line = line })
end

Admin.handlers = {
	admin = function(session: Session, payload: any)
		if not Owner.is(session.player) or type(payload) ~= "table" then
			return
		end
		if type(payload.private) == "boolean" then
			private[session.player.UserId] = payload.private
		end
		local line = payload.line
		if type(line) == "string" and utf8.len(line) and #line <= LONGEST then
			task.spawn(run, session, line)
		end
	end,
}

-- the chat ----------------------------------------------------------------------------------------
-- The owner's screen never sends a command as a message. Should one go out all the same (typed before the
-- panel had arrived), it stops here, before Roblox gives it to anybody.

function Admin.delivers(message: any): boolean
	local source = message and message.TextSource
	if not source or not Owner.isId(source.UserId) then
		return true
	end
	return not private[source.UserId] and string.find(message.Text or "", "^%s*/") == nil
end

local function guard(channel: Instance)
	if channel:IsA("TextChannel") then
		(channel :: any).ShouldDeliverCallback = function(message: any): boolean
			return Admin.delivers(message) and ChatGuard.allows(message)
		end
	end
end

-- the panel ------------------------------------------------------------------------------------------

local function catalog(): { any }
	local out = {}
	for _, command in AdminCommands.List do
		local entry = table.clone(command) :: any
		entry.run = nil
		table.insert(out, entry)
	end
	return out
end

local function welcome(player: Player)
	if not Owner.is(player) then
		return
	end
	private[player.UserId] = nil
	local home = player:WaitForChild("PlayerGui", 60)
	if not home or not Owner.is(player) or home:FindFirstChild(KIT) then
		return
	end
	local holder = Instance.new("ScreenGui")
	holder.Name = KIT
	holder.ResetOnSpawn = false
	for _, module in Server.OwnerKit:GetChildren() do
		module:Clone().Parent = holder
	end
	holder.Parent = home
	reply(player, { commands = catalog(), groups = AdminCommands.Groups })
end

function Admin.init()
	AdminCommands.init()
	for _, piece in TextChatService:GetDescendants() do
		guard(piece)
	end
	TextChatService.DescendantAdded:Connect(guard)
	Players.PlayerAdded:Connect(welcome)
	for _, player in Players:GetPlayers() do
		task.spawn(welcome, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		private[player.UserId] = nil
	end)
end

return Admin
