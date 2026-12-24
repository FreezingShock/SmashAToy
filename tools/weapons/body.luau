-- Somebody holding a weapon on the mock engine, for tests/held: an Avatar with its tool in one call.
--   local body = require("./body")(Mock, server)
--   local one = body("r15", info, tier, cframe)      one.character, one.limbs, one.tool, one.settle()
return function(Mock: any, server: any)
	local Avatar = require("./avatar")(Mock)
	return function(kind: string, info: any, tier: number, frame: any): any
		local character = Mock.Instance.new("Model", Mock.workspace)
		local made = Avatar.new(character, kind)
		made.HumanoidRootPart.CFrame = frame
		local tool
		if info.bare then
			Mock.require(server:FindFirstChild("GloveView")).wear(character, tier)
			tool = character
		else
			tool = Mock.require(server:FindFirstChild("ToolView")).new(info, tier)
			tool.Parent = character
			Avatar.hold(made, tool, kind)
		end
		return { character = character, limbs = made, tool = tool, settle = Avatar.joints(character) }
	end
end
