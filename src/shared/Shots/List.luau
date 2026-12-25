--!strict
-- Every weapon that shoots, throws or drops something, by tool id. See Kit.luau for what a shot is.
local Kit = require(script.Parent.Kit)

export type Module = {
	length: (Kit.Shot) -> number,
	frame: (Kit.Shot, number, Kit.Put) -> (),
	follows: ((Kit.Shot, number) -> boolean)?,
	cues: (Kit.Shot) -> { Kit.Cue },
}

return {
	anvil = require(script.Parent.anvil),
	blackhole = require(script.Parent.blackhole),
	blaster = require(script.Parent.blaster),
	disc = require(script.Parent.disc),
	dynamite = require(script.Parent.dynamite),
	nuke = require(script.Parent.nuke),
	rocket = require(script.Parent.rocket),
	zapper = require(script.Parent.zapper),
} :: { [string]: Module }
