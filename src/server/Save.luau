-- Player saves on ProfileStore (Vendor/ProfileStore.luau), which locks a save to one server,
-- autosaves it and writes it on shutdown. Nothing here may write over a save that did not load.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Economy = require(ReplicatedStorage.Shared.Economy)
local Rules = require(ReplicatedStorage.Shared.Rules)

local Save = {}

export type Session = {
	data: Rules.Data,
	persists: () -> boolean, -- false in Studio without API access: nothing is kept
	close: () -> (),
	-- Yields until a write holding what `landed` looks for has reached the store, or gives up.
	commit: (landed: (any) -> boolean) -> boolean,
	-- Yields. Leaves a message in another player's save, wherever they are: they get it at once when they
	-- are playing, else when they next join. False when it could not be written.
	mail: (userId: number, message: any) -> boolean,
	-- `take` gets each message left for this player and returns true once it is in the data; the message
	-- then goes with the same write that keeps what it gave.
	listen: (take: (any) -> boolean) -> (),
}

-- `onClosing` runs just before the last write, so the server can put its final state into the data.
-- `onLost` runs when the save stops being ours while the player is still here.
export type Callbacks = { onClosing: (Rules.Data) -> (), onLost: () -> () }

local FAILED = "Your save could not be loaded, so nothing was changed. Please join again in a minute."
local NEWER = "Your save is from a newer version of the game. Please join again to get a new server."

-- Studio never opens a live save: it keeps its own (Config.Save.StudioStore). A Studio test can also
-- play on a throwaway save: set this attribute on ServerStorage to any short name before pressing
-- Play. Each name is its own save. A live server never looks at it.
Save.TEST_ATTRIBUTE = "TestSave"

function Save.testName(): string?
	if not RunService:IsStudio() then
		return nil
	end
	local name = ServerStorage:GetAttribute(Save.TEST_ATTRIBUTE)
	return if type(name) == "string" and name ~= "" then name else nil
end

function Save.new(library: any)
	library.SetConstant("AUTO_SAVE_PERIOD", Config.Save.AutoSavePeriod)
	local test = Save.testName()
	local storeName = Config.Save.Store
	if test then
		-- store names are limited to 50 characters
		storeName = string.sub(`SmashAToy_Test_{test}`, 1, 50)
		print(`[Save] using the throwaway test save "{test}"; live saves are not read or written`)
	elseif RunService:IsStudio() then
		storeName = Config.Save.StudioStore
		print("[Save] using Studio's own save; live saves are not read or written")
	end
	local store = library.New(storeName, {})
	store = store :: any

	local saves = {}
	saves.test = test

	-- Yields. Returns a session, or nil and what to tell the player.
	function saves.open(player: Player, callbacks: Callbacks): (Session?, string?)
		local deadline = os.clock() + Config.Save.LoadTimeout
		local ok, profile = pcall(function()
			return store:StartSessionAsync(`player_{player.UserId}`, {
				Cancel = function()
					return player.Parent ~= Players or os.clock() > deadline
				end,
			})
		end)
		if not ok then
			warn(`[Save] load failed for {player.UserId}: {profile}`)
			return nil, FAILED
		end
		if not profile then
			return nil, FAILED
		end

		-- a save this build cannot read is closed without touching its data
		local read, data = pcall(Rules.load, profile.Data, Economy)
		if not read or not data then
			if not read then
				warn(`[Save] could not read the save of {player.UserId}: {data}`)
			end
			profile:EndSession()
			return nil, if read then NEWER else FAILED
		end

		profile:AddUserId(player.UserId) -- ties the key to the user for data deletion requests
		profile.Data = data

		profile.OnLastSave:Connect(function()
			callbacks.onClosing(data)
		end)
		profile.OnSessionEnd:Connect(function()
			if not library.IsClosing then
				callbacks.onLost()
			end
		end)

		return {
			data = data,
			persists = function()
				return library.DataStoreState == "Access"
			end,
			close = function()
				profile:EndSession()
			end,
			commit = function(landed)
				if library.DataStoreState ~= "Access" then
					return false
				end
				if profile:IsActive() then
					profile:Save()
				end
				local deadline = os.clock() + Config.Save.CommitTimeout
				-- LastSavedData only moves on when the store accepts a write
				while not landed(profile.LastSavedData) do
					if os.clock() > deadline then
						return false
					end
					task.wait(0.1)
				end
				return true
			end,
			mail = function(userId, message)
				return library.DataStoreState == "Access" and store:MessageAsync(`player_{userId}`, message) == true
			end,
			listen = function(take)
				profile:MessageHandler(function(message, processed)
					if take(message) then
						processed()
					end
				end)
			end,
		}
	end

	return saves
end

return Save
