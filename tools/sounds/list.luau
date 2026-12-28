-- lune run tools/sounds/list <out.json>     (from the game folder)
-- Writes the groups of src/shared/Sounds.luau down for page.py.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")

local _, _, shared = Mock.loadProject(".")
fs.writeFile(process.args[1], serde.encode("json", Mock.require(shared:FindFirstChild("Sounds")).Groups))
