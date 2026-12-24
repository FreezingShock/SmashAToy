-- The owner's side of the admin commands. Only the owner's PlayerGui gets a copy (Features/Admin), so this
-- runs on one screen and is handed the client's modules. It decides nothing: every command is a line of
-- text to the server, typed in the chat or put together by the panel.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local home = script.Parent

-- Roblox's own chat commands, which go through as usual
local ROBLOX = { w = true, whisper = true, e = true, emote = true }

return function(Client: Instance)
	local Chat = require(Client:FindFirstChild("Chat")) :: any
	local Hud = require(Client:FindFirstChild("Hud")) :: any
	local Windows = require(Client:FindFirstChild("Windows")) :: any
	local Flight = require(home:WaitForChild("Flight")) :: any
	local toServer = ReplicatedStorage:WaitForChild("ToServer") :: RemoteEvent

	local Kit = {
		commands = {} :: { any },
		groups = {} :: { any },
		private = false,
		last = nil :: any, -- the newest answer
		onChange = function() end, -- the open panel's
	}

	-- names and typed words must not turn into colors
	local function plain(text: string): string
		return (string.gsub(string.gsub(string.gsub(text, "&", "&amp;"), "<", "&lt;"), ">", "&gt;"))
	end
	local function note(text: string, color: string)
		Chat.note(`<font color="#{color}">{plain(text)}</font>`)
	end

	function Kit.send(line: string)
		toServer:FireServer("admin", { line = line })
	end

	function Kit.setPrivate(on: boolean)
		Kit.private = on
		Chat.setPrivate(on)
		toServer:FireServer("admin", { private = on })
		note(if on then "Admin chat is on. Nobody sees what you type, until you type /adminchat again." else "Admin chat is off. Everyone sees your messages again.", "FF9BE9")
		Kit.onChange()
	end

	local function isOpen(): boolean
		return Hud.isWindow("admin")
	end

	function Kit.open()
		if isOpen() then
			Hud.closePanel()
		elseif Hud.free() then
			Hud.open("admin")
		else
			note("The panel opens once this game, talk or show is over. Commands still work here.", "FFD595")
		end
	end

	-- one line from the text box; true keeps it here
	local function hold(text: string, slash: boolean): boolean
		local word, rest = string.match(text, "^/%s*(%S*)%s*(.*)$")
		if not word then
			if text == "" then
				if slash then
					Kit.open()
				end
				return slash
			elseif Kit.private then
				note(`Only you: {text}`, "FF9BE9")
				return true
			end
			return false
		end
		word = string.lower(word)
		if word == "" or word == "admin" or word == "panel" then
			Kit.open()
		elseif word == "adminchat" then
			Kit.setPrivate(not Kit.private)
		elseif ROBLOX[word] and not Kit.private then
			return false
		else
			note(`/{word}{if rest == "" then "" else " " .. rest}`, "B0F4FF")
			Kit.send(text)
		end
		return true
	end

	function Kit.receive(payload: any)
		if payload.commands then
			Kit.commands, Kit.groups = payload.commands, payload.groups
			return
		end
		if payload.act == "fly" then
			Flight.fly(payload.speed)
			return
		elseif payload.act == "noclip" then
			Flight.noclip()
			return
		end
		Kit.last = payload
		if isOpen() then
			Kit.onChange()
		else
			note(payload.text, if payload.confirm then "FFD92E" elseif payload.ok then "C9FFAE" else "FFA0A8")
		end
	end

	Chat.hold = hold
	Windows.register("admin", (require(home:WaitForChild("Window")) :: any)(Client, Kit))
	Players.LocalPlayer.CharacterAdded:Connect(Flight.stop)
	Chat.setPrivate(false)
	return Kit
end
