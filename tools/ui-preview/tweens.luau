-- Tweens that really move, unlike the test engine's, for films. Returns a function to call every frame.
return function(Mock: any): () -> ()
	local tweens: { [any]: any } = {}
	rawget(Mock.game:GetService("TweenService"), "_props").Create = function(_, object, info, goal)
		local mine = {}
		return {
			Cancel = function()
				tweens[mine] = nil
			end,
			Play = function()
				local from = {}
				for key in goal do
					from[key] = if object[key] == nil then (if key == "Scale" then 1 else 0) else object[key]
				end
				-- a newer tween of the same property wins
				for other, tween in tweens do
					if tween.object == object then
						for key in goal do
							tween.goal[key] = nil
						end
						if not next(tween.goal) then
							tweens[other] = nil
						end
					end
				end
				tweens[mine] = { object = object, from = from, goal = table.clone(goal), start = Mock.now + (info.DelayTime or 0), info = info }
			end,
		}
	end
	local function ease(info: any, t: number): number
		local style = if info.EasingStyle then info.EasingStyle.Name else "Quad"
		local function into(x: number): number
			return if style == "Linear" then x elseif style == "Back" then x * x * (2.7 * x - 1.7) elseif style == "Quart" then x ^ 4 else x * x
		end
		return if info.EasingDirection and info.EasingDirection.Name == "In" then into(t) else 1 - into(1 - t)
	end
	return function()
		for id, tween in tweens do
			local t = math.clamp((Mock.now - tween.start) / math.max(tween.info.Time, 1e-3), 0, 1)
			local f = ease(tween.info, t)
			for key, goal in tween.goal do
				local from = tween.from[key]
				tween.object[key] = if type(goal) == "number" then from + (goal - from) * f else from:Lerp(goal, f)
			end
			if t >= 1 then
				tweens[id] = nil
			end
		end
	end
end
