-- Proximity prompts and key caps.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")

local V, CF = roblox.Vector3, roblox.CFrame
local client, check, load = Arcade.client, Arcade.check, Arcade.load

local game = Arcade.start()
game.enter()
local player, gui, rootPart, find = game.player, game.gui, game.rootPart, game.find

-- proximity prompts ----------------------------------------------------------
do
	local service = Mock.game:GetService("ProximityPromptService")
	local Styles = load("PromptStyles")
	local Anim = Mock.run(client:FindFirstChild("PromptAnim"))
	for name, preset in Styles.Presets do
		check(table.find(Anim.Names, preset.enter), name .. " uses a known animation")
	end
	for _, name in Anim.Names do
		local inside, gone = Anim.enter(name, 1), Anim.exit(name, 0)
		check(inside.scale == 1 and inside.x == 0 and inside.y == 0 and inside.rot == 0, name .. " settles")
		check(gone.scale == 0 and Anim.exit(name, 0.001).scale < 0.05 and Anim.enter(name, 0).scale < 0.05, name .. " starts and ends hidden")
	end
	for _, prompt in Mock.game:GetService("CollectionService"):GetTagged(Styles.Tag) do
		check(prompt.Style == roblox.Enum.ProximityPromptStyle.Custom, "prompt is custom")
		check(Styles.Presets[prompt:GetAttribute("PromptStyle")], "prompt names a preset")
	end

	local prompt = find("ClawMachine"):FindFirstChild("PromptPoint"):FindFirstChild("Claw")
	local function card()
		for _, view in gui:GetChildren() do
			if view.Name == "Prompt" and view.Adornee == prompt.Parent then
				return view
			end
		end
		return nil
	end
	-- out of the way, then close enough for the beacon but not the card
	rootPart.CFrame = CF.new(prompt.Parent.Position + V.new(0, 500, 0))
	Mock.step(1)
	check(not card(), "nothing shows from far away")
	rootPart.CFrame = CF.new(prompt.Parent.Position + V.new(0, 0, 18))
	Mock.step(0.6)
	check(card() and card().Beacon.Visible and not card().Card.Visible, "coming closer shows the beacon")
	service.PromptShown:Fire(prompt, roblox.Enum.ProximityPromptInputType.Keyboard)
	Mock.step(0.8)
	check(card().Card.Visible and not card().Beacon.Visible, "in reach opens the card")
	check(card().Card.Heading.Title.Text == "Claw Machine" and card().Card.Action.Text == "PLAY", "card says what it does")
	check(card().StudsOffsetWorldSpace.Y > 1, "the card floats over its part")
	prompt:SetAttribute("PromptRarity", "Divine")
	Mock.step(0.1)
	check(card().Card.Heading.Plate.Visible, "a rarity machine wears its rarity")
	local input = Mock.game:GetService("UserInputService")
	local top, face = card().Card.KeyCap.Top, card().Card.Face
	local rest = face.Position.Y.Offset
	input.InputBegan:Fire({ KeyCode = prompt.KeyboardKeyCode })
	Mock.step(0.3)
	check(top.Position.Y.Offset > 0 and face.Position.Y.Offset > rest, "the key and its button click down")
	input.InputEnded:Fire({ KeyCode = prompt.KeyboardKeyCode })
	Mock.step(0.3)
	check(top.Position.Y.Offset == 0 and face.Position.Y.Offset == rest, "and spring back")
	service.PromptTriggered:Fire(prompt, player)
	Mock.step(0.5)
	service.PromptHidden:Fire(prompt)
	Mock.step(0.6)
	check(card().Beacon.Visible and not card().Card.Visible, "stepping back folds it into the beacon")
	check(card().StudsOffsetWorldSpace.Y == 0, "the claw beacon stays under the prizes")
	rootPart.CFrame = CF.new(prompt.Parent.Position + V.new(0, 500, 0))
	Mock.step(0.6)
	check(not card(), "walking away removes it")

	-- an attribute restyles one object
	prompt:SetAttribute("PromptEnter", "spin")
	check(Styles.resolve(prompt).enter == "spin" and Styles.resolve(prompt).icon == "claw", "attributes override the preset")
	prompt:SetAttribute("PromptEnter", nil)

	do
		local input = Mock.game:GetService("UserInputService")
		local KeyCap = Mock.run(client:FindFirstChild("KeyCap"))
		local downs = {}
		local cap = KeyCap.new({
			text = "1",
			size = 30,
			onDown = function(down)
				table.insert(downs, down)
			end,
		})
		cap.bind({ roblox.Enum.KeyCode.One })
		input.InputBegan:Fire({ KeyCode = roblox.Enum.KeyCode.One })
		Mock.step(0.5)
		check(cap.isDown(), "a bound key holds the cap down")
		input.InputEnded:Fire({ KeyCode = roblox.Enum.KeyCode.One })
		Mock.step(0.3)
		check(not cap.isDown() and downs[1] == true and downs[2] == false, "letting go springs it back")
		cap.tap()
		check(cap.isDown(), "a tap clicks")
		Mock.step(0.3)
		check(not cap.isDown(), "and comes back up")
		cap.set("SPACE")
		check(cap.root.Size.X.Offset > 40, "a long name widens the cap")
		cap.root:Destroy()
	end
end

Arcade.done("prompt")
