-- lune run tools/sounds/mix <in.json> <out.json>     (from the game folder)
-- Runs a scene's sounds, { { seconds, id, length } ... } in order, through the game's own SoundMix.
-- Writes how loud each is played, 0 for one that is left out. For polish.py's `heard`.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")

local _, _, shared = Mock.loadProject(".")
local mix = Mock.require(shared:FindFirstChild("SoundMix")).new()
local out = {}
for i, one in serde.decode("json", fs.readFile(process.args[1])) do
	out[i] = mix.ask(one[2], one[1] + 100, one[3]) or 0
end
fs.writeFile(process.args[2], serde.encode("json", out))
