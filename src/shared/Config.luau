-- Feel and performance numbers. Money, health and QTE windows live in Economy.luau.
local Config = {}

Config.VoxelSize = 0.7 -- studs per voxel of a toy on the smash pad
Config.PlainGrid = { 22, 24, 20 } -- the most voxels a toy has at that size; a finer one (Eternal and up) gets smaller voxels
Config.MaxToyWidth = 27 -- studs; the room the smash pad has, enough for every Colossal toy
Config.MaxToyHeight = 30 -- the skylight over the pad is what makes room for this
Config.MaxMergeEdge = 4 -- voxels; longer runs are split into more parts

-- loose pieces: the server's numbers (Loose.luau), then how they look (client/Voxels.luau)
Config.Debris = {
	MaxPerPlayer = 240, -- loose pieces; past this, new voxels go into existing pieces
	VoxelsPerPiece = 8, -- a big break makes a piece for about this many voxels, more on a bigger toy
	PerFrame = 36, -- pieces the server places in one frame; a bigger break carries on in the next ones
	Crowded = 60, -- past this many on the floor they may lie closer together
	GroupAfter = 10, -- seconds a piece lies uncollected before it joins its neighbours
	GroupRadius = 5, -- studs round a pile that it draws pieces in from
	GroupLeast = 3, -- fewer than this are left as they are
	GroupEdge = 2.8, -- studs, the biggest a pile is drawn
	PilesAtOnce = 2, -- a floor full of old pieces joins up a few piles at a time,
	PilePace = 0.15, -- this many seconds apart, so no frame has to redraw it all
	MaxEdge = 1.7, -- studs, so pieces look like voxels and not boulders, whatever the toy's size
	Gap = 0.5, -- studs kept clear between pieces lying on the pad
	TagRoom = 2.2, -- and at least this from middle to middle, so each price tag can be read
	LeastVoxels = 2, -- a light hit makes fewer pieces rather than crumbs worth nothing
	CollectRadius = 6,
	See = 110, -- studs from the pad within which other players see the pieces

	Outlines = 64, -- pieces that wear a voxel outline, the nearest ones; every piece has a glowing slab
	PhoneOutlines = 16,
	FlyOutlines = 40, -- the same for pieces in the air, which move every frame
	PhoneFlyOutlines = 12,
	Labels = 44, -- price tags at once, for the nearest pieces
	PhoneLabels = 14,
	FirstLabels = 2, -- price tags before the first sale: the Core's, and one for all the other parts together
	Cards = 10, -- of those, the most that show the whole card; the rest show the coins only
	PhoneCards = 4,
	PhoneScale = 1.7, -- how much bigger a card is on a phone, where its numbers were too small to read
	LabelRange = 46, -- studs from the camera
	Crumbs = 90, -- little blocks in the air at once, for looks only
	PhoneCrumbs = 32,
	Trails = 14, -- ribbons at once: hot chunks from a blast, and pieces flying to the bag
	Stream = 0.035, -- seconds between pieces leaving for the bag
	StreamMost = 0.45, -- a big pile still leaves within this
	Streak = 0.9, -- seconds without a pickup before the "+10" goes into the bag and starts over
}

-- how attacks look (shared/AttackPose, client/Attack)
Config.Attack = {
	See = 110, -- studs from the camera within which weapons and arms are animated
	Tell = 130, -- studs within which other players are told about an attack
	Blink = 45, -- studs the body may be from the character while it attacks; the character stays put
	Ring = 18, -- studs from the middle of the toy that a strike is judged to come from
	Dash = 4, -- studs: further than this and the body blinks there instead of dashing
	Edge = 1, -- studs outside the pad that a player swinging at the toy is moved to
	Room = 2, -- studs from the toy instead, with Reduce Motion on
	Stand = 17, -- and the furthest from the middle of it, inside every close-up weapon's reach
	Slide = 60, -- studs a second they slide there
	Crouch = 0.45, -- studs it may sink to reach a low spot
	BlendIn = 0.07, -- seconds from walking into an attack, and back out
	BlendOut = 0.28,
	Jolt = 0.3, -- seconds a hit knocks the toy off its spot
	Point = 70, -- studs from which a shot still homes in on the toy, when the pointer is on it
	Range = 60, -- studs a shot with no toy to hit flies at most
	Near = 9, -- and at least, so a click at your own feet still shoots ahead
	Turn = 20, -- how fast the character turns to what it shoots at
	Face = 0.7, -- seconds it keeps facing that way after a shot
}

-- hired workers on the floor (server/Crew, server/WorkerFight, client/WorkerView)
Config.Workers = {
	Walk = 9, -- studs a second, times the worker's speed
	Slower = 1.5, -- a worker swings this much slower than a player holding the same weapon
	Power = 0.6, -- and its hits are this strong, before what the worker itself adds
	Least = 0.4, -- seconds between two swings at least: faster weapons hit harder instead, to send less
	Quickest = 2, -- an attack is never played faster than this
	Tell = 95, -- studs within which players are told what a worker does
	Ring = 9, -- studs from the middle of a zone's toy that a strike comes from
	-- its own smash zone. A toy pays this share of a minute's Economy.Income at the player's rarity
	Pay = 0.006,
	Longest = 14, -- seconds a zone's toy lasts at most, however weak the crew is
	Gold = 0.04, -- chance of a golden toy, times the worker's luck
	GoldPay = 4,
	Toys = 5, -- toys smashed between two strolls round the Arcade
	Stroll = 14, -- seconds one lasts
	Walks = 9, -- and the walking there and back at ordinary speed, for what they earn while nobody watches
	Falls = 0.75, -- share of a toy that has to be hit off; the rest drops by itself (same sum)
	-- pay for the time the player was away: seconds it takes at least, seconds from which it gets a screen of
	-- its own instead of a line, seconds that are paid at most (Nate: full pay for the first 2
	-- hours), and seconds it waits for Roblox to name the player's passes
	Away = { Least = 60, Show = 600, Most = 7200, Wait = 12 },
	-- working a machine: seconds for one go, before the worker's spin speed
	Play = { claw = 14, drop = 16, cannon = 18 },
	Reach = 4, -- studs round the worker that it sweeps parts up from, times its reach
	Sweep = 0.45, -- seconds a pick-up takes
	CoreWait = 5, -- seconds a Core is left for the player before a worker takes it
	SellAt = 0.9, -- how full the bag is when it goes to sell
	SellWait = 12, -- or this long after the last part was picked up, with anything in it
	See = 120, -- studs from the camera within which workers move and are animated
	Numbers = 55, -- and within which their hits show numbers
}

-- smashing together in somebody's Arcade (shared/Coop, server/Coop)
Config.Coop = {
	Near = 42, -- studs from the pad within which a visitor joins in, and the further point where they stop
	Leave = 47,
	Pause = 1.2, -- seconds inside before the visitor is told they can help
	Greet = 180, -- seconds before the same Arcade says so again
	Active = 4, -- seconds after a hit that a player still counts as smashing
	Boost = 0.2, -- every hit is this much stronger for each extra player smashing the toy
	MaxBoost = 0.8,
	Together = 0.4, -- seconds between two players' hits that make them a team hit
	TeamHit = 1.5, -- which is this much stronger
	Again = 1.2, -- seconds between team hits
	Share = 0.4, -- of what a helper breaks off, dropped again as parts of their own
	TiersAbove = 1, -- a helper's parts pay at most like a toy this many rarities over their own claw
	CoreShare = 0.25, -- of the Core's worth, to a helper who smashed enough, on top
	Least = 0.05, -- of the toy: enough for that
}

Config.PullRange = 11 -- studs from the pad centre that pulled pieces may land

-- What other players see of a play at a machine, a sale or a rebirth (server/Spectate, client/Spectate)
Config.Spectate = {
	Near = 80, -- studs from the machine within which others are told, and the further point where that stops
	Far = 95,
	Peek = 0.2, -- seconds between two words on where the player aims
	Longest = 32, -- seconds a prize is held up at most, when its owner's screen never says it is done
	Worker = 6, -- and a new worker, which stays nowhere
	Shows = 3, -- plays drawn at once, the nearest first; on a slow device one
	Idle = 60, -- studs from the camera within which the nearest other Arcade's machines show their toys
	Hold = 1.1, -- seconds the prize takes from its machine into the player's hands
	Prize = 2.6, -- its longest side there
	Loud = 0.45, -- of the owner's own loudness, close by; silent at Hear
	Hear = 60,
}

-- The claw machine. Positions are studs from the machine's floor centre, front toward +Z.
-- The model (Models/claw_machine.luau), the server and the client all read these.
Config.Claw = {
	Floor = 4, -- top of the pit floor
	ToySize = 1.85, -- longest side of a toy in the pit
	ToyMax = 2.2, -- the most a big size can stretch that; spots are 2.2 apart
	-- one toy per spot: two full rows, and a short front row beside the shaft
	Cells = {
		{ -4.4, -2.5 }, { -2.2, -2.5 }, { 0, -2.5 }, { 2.2, -2.5 }, { 4.4, -2.5 },
		{ -4.4, -0.25 }, { -2.2, -0.25 }, { 0, -0.25 }, { 2.2, -0.25 }, { 4.4, -0.25 },
		{ 0, 2.05 }, { 2.2, 2.05 }, { 4.4, 2.05 },
	},
	Jitter = 0.08, -- studs a toy may stand off its spot
	Turn = 10, -- degrees a toy may be turned
	Hole = { x = -3.5, z = 2.3, w = 3.1, d = 2.5 },
	Stick = { x = -1.2, z = 5.25 },
	Button = { x = 1.7, z = 5.25 },

	-- the claw at rest: trolley height, hub height, and where the prongs hinge on the hub
	Pivot = 12.5,
	Hub = 11.5,
	Hinge = { r = 0.55, y = -0.3 },
	Prongs = { 90, 210, 330 }, -- degrees around the hub
	PalmBelow = 0.6, -- hub centre to the pad that touches a toy
	TipBelow = 2.35, -- hub centre to the prong tips
	Range = { x = 4.9, z = 3 }, -- how far the cards can push the claw from the centre
	TouchRadius = 0.3, -- the claw touches a toy this far past its edge
	-- the middle of the toys, from which the trip after GRAB! is timed (Claw.travel)
	Start = { x = 0.6, z = -0.7 },
	-- while picking, the claw follows the lit toy on a spring: how hard it pulls, how fast it calms, studs per second
	Glide = { Pull = 70, Calm = 11.5, Speed = 15 },
	-- how long the claw takes from GRAB! to the dice: studs per second, and never shorter than this
	Travel = { Speed = 6.5, Least = 0.6 },

	AimLower = 2.6, -- how far the claw hangs while aiming: its tips stay clear of the tallest toy
	CarryLower = 0.9,

	-- the light that runs over the toys after GRAB and stops on the one that is won, in seconds
	Chase = {
		Scatter = 0.3, -- the toys next to the pick light up one after another
		Time = 1.6, -- from the light's first hop to where it stops
		Hops = 13, -- each to a toy next to the last (Claw.wander)
		Slow = 1.9, -- over 1 it slows down towards the end
		Hold = 0.25, -- it stands there
		Slam = 0.32, -- the claw comes down and shuts
		Lift = 0.5, -- the toy comes up to the camera
		Rush = 0.9, -- the claw's dice all hit within this
		Fly = 0.42, -- a die's flight into the toy
		Stamp = 1, -- the finished toy stays this long before the claw takes it to the hole by itself
		Carry = 0.36, -- over to the hole
		Fall = 0.5, -- the claw opens and the toy drops down it
		Hurry = 0.35, -- after a press everything takes this share of its time: nothing is left out
	},

	-- timing, in seconds
	DropTime = 0.75, -- press to touching the toy
	Bite = 0.3, -- how long the prongs take to close
	Answer = 1.5, -- seconds after touching a toy that the server's word may still come
	LiftTime = 0.95,
	CarrySpeed = 6.5, -- studs per second
	-- the cards between the drop and the grab, in seconds. Together 2 to 3, however many dice there are
	Drift = {
		Spin = 0.3, -- all dice tumble this long, then stop one by one
		Stop = 0.2, -- from the first die that stops to the last
		Wait = 0.35, -- from there until the dice start hitting, so that they can be read
		Rush = 0.8, -- all of them hit within this, evenly spread
		Fly = 0.32, -- a die's flight from its place to the claw; the next may leave before it is there
		-- extra seconds the last dice keep tumbling before a rare roll, by its rank (DiceKinds)
		Tease = { 0, 0.15, 0.3, 0.5, 0.7, 0.9, 1, 1.1, 1.3 },
		-- how long an effect plays before the next card
		Show = { twin = 0.3, trait = 0.5, scramble = 0.5, sweet = 1.2, grow = 1.6, enchant = 2.2, rankup = 2.4,
			jackpot = 2.8, mythic = 3.8, bigbang = 4.4, vault = 4.4, divine = 6.4 },
		Settle = 0.2, -- after the last one, before the claw goes down
		Follow = 11, -- how fast the claw swings to where a push sends it
		Hop = 2.6, -- how high toys jump when they trade places
		Lost = 4, -- with no answer for this long, the player aims again
	},
	Latency = 0.6, -- how late a press message may arrive
	PlayRange = 16, -- studs from the machine a game can start
	IdleRange = 90, -- studs from you or your camera within which your own machine shows its toys

	-- the reveal, in a chamber at the bottom of the shaft
	ChamberAt = { 0, -160, 0 },
	RevealSize = 5.2, -- longest side of the prize
	SkipAfter = 0.7, -- a click this soon after a phase starts is left over from the last one
	AutoClose = 14,
}

-- a ticket, coin, capsule or fuse going into its machine before the game (client/Insert), in seconds
Config.Insert = {
	Fly = 0.42, -- from the stand to the opening
	Line = 0.07, -- held there
	Push = 0.17, -- in
	Settle = 0.12, -- the machine takes it, then the game is on
	Skip = 0.12, -- a press this soon is left over from PLAY
	Glow = 0.8, -- how long the machine stays lit, into the game
}
-- what the server adds to a game's clock for it
Config.Insert.Time = Config.Insert.Fly + Config.Insert.Line + Config.Insert.Push + Config.Insert.Settle

-- Toy Drop, the peg board machine. Studs from the machine's floor centre, front toward +Z. The model
-- (Models/Drops), the server and the client all read these.
Config.Drop = {
	Step = 0.82, -- from one column to the next
	Floor = 4.2, -- the floor of the cups
	Wall = 6.1, -- the top of the walls between them
	Row = 0.72, -- from one row of pegs down to the next
	LastRow = 7.0, -- height of the lowest row
	Peg = 0.34, -- across
	Ball = 0.86, -- the capsule, across
	Mouth = 14.9, -- the capsule's middle as it hangs in the chute, well clear of the first pegs
	Deep = 0.1, -- how far to the front of the middle the capsule and the toys are
	ToySize = 1.32, -- longest side of a toy in a cup
	ToyWide = 1.42, -- the most a big size can stretch that
	ToyTall = 1.75,

	-- seconds
	Rush = 13, -- how much faster the capsule falls each second once the player hurries it, times its own speed
	RushMost = 7,
	First = 0.4, -- from the chute to the first peg
	Beat = 0.3, -- from one row to the next
	Last = 0.36, -- from the last peg into the cup
	Aim = 14, -- the chute lets go by itself after this
	Slide = 0.32, -- the toys moving over by a cup
	Open = 0.3, -- the capsule bursting and the trapdoor under the toy opening
	Dive = 0.48, -- the toy falling through it, with the camera behind
	Lost = 4, -- without an answer for this long, the player aims again
	Skip = 0.12, -- a click this soon after a phase starts is left over from the last one
	Longest = 30, -- the server finishes a drop itself after this
	PlayRange = 16, -- studs from the machine a drop can start
}

-- Toy Cannon. Studs from the machine's floor centre, front toward +Z. The rules (shared/Cannon) count in
-- the field's own units; Scale turns those into studs, and Deck and Mouth say where the field begins.
Config.Cannon = {
	Scale = { 0.75, 0.88, 0.52 }, -- across, up and away
	Deck = 3.2, -- height of the field's floor
	Mouth = 5, -- how far in front of the middle the muzzle is
	ToySize = 1.3, -- longest side of a toy
	ToyWide = 1.5, -- the most a big size can stretch that
	ToyTall = 1.5,
	Ball = 0.5,
	Hatch = { z = 3.1, w = 2.4, d = 1.5 }, -- the trapdoor between the cannon and the first row

	-- seconds
	Aim = 20, -- for each ball; the cannon fires by itself after this
	Between = 0.7, -- from a miss to the next ball
	Open = 0.62, -- the toy flying from its row to the trapdoor
	Dive = 0.48, -- falling through it, with the camera behind
	Skip = 0.12, -- a click this soon after a phase starts is left over from the last one
	Tap = 0.1, -- a hold shorter than this was a click, not a shot
	PlayRange = 16, -- studs from the machine a round can start
	IdleRange = 48, -- studs from you or your camera within which its toys are drawn: there are many
}

-- player saves
Config.Save = {
	-- changing this name starts everyone over. Changed 2026-12-22 to drop all progress from before
	-- (it was "SmashAToy_Players"). Do not change it again for a format change: add a version
	-- (docs/guides/saves.md).
	Store = "SmashAToy_Progress",
	-- every Play in Studio uses this one, so a build the live game does not have yet can never
	-- upgrade a live save past what the live game can read
	StudioStore = "SmashAToy_Studio",
	AutoSavePeriod = 120, -- seconds; leaving and shutdown save as well
	LoadTimeout = 90, -- seconds; long enough to take over from a server that still holds the save
	CommitTimeout = 20, -- seconds to confirm a purchase reached the store before asking Roblox to retry
}
-- a press that lands this soon after HIRE is the second half of a double click, not a level
-- The Worker Chute (client/ChuteGame, server/WorkerChute); times are seconds, lengths studs in the machine's space
Config.Chute = {
	PlayRange = 18,
	Idle = 25, -- without an answer the server finishes the ride
	Floors = 6,
	Top = 16.6, -- the highest row of doors
	Step = 2.35, -- and from one row to the next
	Half = 3.9, -- half a row's width
	Deep = 0.2,
	Card = 0.22, -- to read what a floor brings; a calm one has nothing to read
	Drift = 0.4, -- floating down to the doors, wind and shift included
	Choose = 0.35, -- over the door, while the fan can still be used
	Stand = 0.1, -- and once it is used
	Through = 0.2,
	Tally = 0.09, -- between two labels of a skipped ride
	Fan = 0.4,
	Dive = 0.7, -- down the pipe at the bottom
	AutoClose = 12,
}

-- the store gains decorations as total upgrade levels (plus unlocked tiers) reach these
Config.StoreStages = { 3, 7, 12, 18 }

-- the arcade map (positions are in MapLayout.json)
Config.StarterToy = true -- a new player finds one free toy on their pad
Config.StatueSize = 9 -- studs, the showcase toy in the hall

-- the ceiling line of waiting toys (server/Conveyor, client/BeltQueue); where it hangs is MapLayout.queueLine
Config.Conveyor = {
	ToySize = 4.2, -- studs, the longest side of a waiting toy
	ToyMax = 5.2, -- the most a big size can stretch that
	Wait = 1.5, -- seconds the pad stays empty before the next toy comes
	Carry = 0.9, -- seconds the arm takes to bring it over the pad
	Fall = 0.5, -- seconds to drop, growing to full size
	Settle = 0.3, -- seconds it squashes and springs back once down
	Retract = 0.35, -- seconds the arm takes to pull back
	Step = 0.55, -- seconds for the line to move up
	Lower = 0.85, -- seconds a claw takes to lower a toy just won onto an empty pad
	LetGo = 0.2, -- then to open
	Leave = 0.5, -- and to go back up out of sight
	Dip = 5.6, -- studs a toy sent to the front drops, to pass under the others
}

-- pop-ups (Popups.luau): seconds, and what makes a sale big
Config.Popups = {
	Hold = 3,
	PerLine = 1.1, -- more for each further line of text
	Win = 0.6, -- more for a win
	Max = 8,
	Least = 1.2, -- a message stays at least this long before a newer one takes its place
	Waiting = 6, -- messages that can wait their turn
	Banner = 1.9,
	SaleShares = { 0.1, 0.5 }, -- a sale worth this share of the coins already held is big, then huge
}

-- how close (studs) a player walks to a machine to add it to the collection book
Config.Codex = { SeeRange = 12 }

Config.Rarity = {
	Common = { tier = 1, color = Color3.fromRGB(190, 196, 204) },
	Uncommon = { tier = 2, color = Color3.fromRGB(96, 200, 120) },
	Rare = { tier = 3, color = Color3.fromRGB(80, 150, 255) },
	Epic = { tier = 4, color = Color3.fromRGB(180, 100, 240) },
	Legendary = { tier = 5, color = Color3.fromRGB(255, 180, 40) },
	Mythic = { tier = 6, color = Color3.fromRGB(255, 80, 200) },
	Divine = { tier = 7, color = Color3.fromRGB(90, 235, 255) },
	Astral = { tier = 8, color = Color3.fromRGB(255, 232, 140) },
	Primal = { tier = 9, color = Color3.fromRGB(255, 70, 48) },
	Abyssal = { tier = 10, color = Color3.fromRGB(0, 214, 178) },
	Eternal = { tier = 11, color = Color3.fromRGB(214, 164, 92) },
	Paradox = { tier = 12, color = Color3.fromRGB(232, 230, 250) },
	Infinite = { tier = 13, color = Color3.fromRGB(170, 120, 255) },
	Cosmic = { tier = 14, color = Color3.fromRGB(127, 168, 255) },
	Singularity = { tier = 15, color = Color3.fromRGB(255, 150, 24) },
}

-- the toy's reactions
Config.WinceTime = 0.45 -- seconds the "ouch" face shows after a hit
Config.WobbleTime = 0.4
Config.WobbleDegrees = 4
Config.ShiverDegrees = 1.6 -- constant trembling when nearly smashed
Config.SqueakGap = 0.35 -- seconds between squeaks, so fast tools do not chatter

-- what weapons shoot, throw and drop (client/Shots)
Config.Shots = {
	Most = 5, -- shots drawn at once, everyone's together
	Spare = 120, -- parts kept for the next shot
	Sheets = 40, -- and glowing pictures
	Bits = 28, -- blocks of the toy an effect may touch
	PhoneDetail = 0.55, -- share of the pieces drawn on a phone
	OthersDetail = 0.7, -- and for other players' shots
}

-- the smash meter
Config.Frenzy = {
	Seconds = 6,
	Full = 100,
	PerToy = 70, -- meter filled by smashing one whole toy
	MaxPerHit = 34, -- so one huge blast cannot fill it alone
	Interval = 0.5, -- tools swing this much sooner during a frenzy
	Cooldown = 0.35, -- and recharge in this share of the time
}

-- a Keeper putting itself back together on the pad (client/KeeperShow): nobody hits it before it stands
Config.Keepers = { Rebuild = 1.7 }

-- studs per voxel of a plain toy on the smash pad: the end-game toys have more voxels in the same space
function Config.voxel(grid: { number }): number
	local most = Config.PlainGrid
	return Config.VoxelSize * math.min(1, most[1] / grid[1], most[2] / grid[2], most[3] / grid[3])
end

return Config
