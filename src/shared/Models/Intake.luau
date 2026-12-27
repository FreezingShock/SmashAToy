--!strict
-- Where what a play costs goes into each toy machine: a ticket into the reader on the front of the claw's
-- desk, a coin into the gold slot on top of it, a capsule down the glass tube of Toy Drop, a fuse into the
-- breech of the Toy Cannon. The machines draw the openings here (Claws/Kit, Drops/Cabinet, Cannons/Booth)
-- and client/Insert flies things into them. The same place at every rarity and stage, in the machine's space.
local Config = require(script.Parent.Parent.Config)

local Intake = {}

local DESK, DROP = Config.Claw.Floor, Config.Drop.Floor

-- the middle of each opening
Intake.Reader = Vector3.new(4.3, DESK - 0.55, 6.75)
Intake.Coin = Vector3.new(4.3, DESK + 0.24, 5.2)
Intake.Tube = Vector3.new(3.6, DROP + 1.92, 3.5)
Intake.Breech = Vector3.new(0, Config.Cannon.Deck + 1.16, Config.Cannon.Mouth + 1.92)

-- where what a play costs floats, waiting, on each machine (client/Plays): over its opening, or for the cannon
-- beside the gun, clear of the toys
Intake.Floats = {
	claw = Vector3.new(4.3, DESK + 1.75, 6.5),
	drop = Intake.Tube + Vector3.new(0, 1.7, 0.3),
	cannon = Vector3.new(3.6, Config.Cannon.Deck + 3.3, 6.4),
} :: { [string]: Vector3 }

export type Way = {
	from: string, -- the machine whose floating one goes in (ToyMachines)
	at: CFrame, -- the thing just outside the opening, turned the way it goes in
	push: Vector3, -- and how far in from there
	mouth: Vector3,
	size: number, -- against the one that floats
	keep: boolean?, -- it stays where it went in while the game is on
	eye: Vector3, -- the camera, close to the opening
	look: Vector3,
	fov: number,
	edge: { x: number, y: number, z: number, wide: number }, -- the front edge that lights up, and from where
}

Intake.Ways = {
	ticket = {
		from = "claw",
		-- lying flat, its picture up, one short end first
		at = CFrame.fromMatrix(Intake.Reader + Vector3.new(0, 0, 1.5), Vector3.new(0, 0, -1), Vector3.new(1, 0, 0)),
		push = Vector3.new(0, 0, -3.1), mouth = Intake.Reader, size = 1,
		eye = Vector3.new(2.3, 6.7, 13.2), look = Vector3.new(4.2, 3.6, 6.6), fov = 48,
		edge = { x = 4.3, y = DESK - 0.45, z = 6.43, wide = 11.4 },
	},
	coin = {
		from = "claw",
		at = CFrame.new(Intake.Coin + Vector3.new(0, 0.6, 0)), push = Vector3.new(0, -1.15, 0), mouth = Intake.Coin, size = 0.63,
		eye = Vector3.new(1.9, 7.4, 11.4), look = Vector3.new(4.1, 4.1, 5.4), fov = 46,
		edge = { x = 4.3, y = DESK - 0.45, z = 6.43, wide = 11.4 },
	},
	capsule = {
		from = "drop",
		at = CFrame.new(Intake.Tube + Vector3.new(0, 0.75, 0)), push = Vector3.new(0, -1.5, 0), mouth = Intake.Tube, size = 0.42,
		eye = Vector3.new(1.7, 8.6, 11), look = Vector3.new(3.4, 5.6, 3.4), fov = 48,
		edge = { x = 3.6, y = 3.3, z = 4.5, wide = 10.4 },
	},
	fuse = {
		from = "cannon",
		at = CFrame.new(Intake.Breech + Vector3.new(0, 0.62, 0)), push = Vector3.new(0, -0.44, 0), mouth = Intake.Breech, size = 0.5, keep = true,
		eye = Vector3.new(-2.2, 7.3, 12), look = Vector3.new(0, 4.5, 6.6), fov = 44,
		edge = { x = 0, y = Config.Cannon.Deck - 0.15, z = 7.1, wide = 13.4 },
	},
} :: { [string]: Way }

return Intake
