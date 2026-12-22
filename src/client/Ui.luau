-- Shared look for every piece of the interface: chunky dark cards with bright accents.
local Ui = {}

Ui.Colors = {
	panel = Color3.fromRGB(34, 36, 52),
	card = Color3.fromRGB(50, 53, 76),
	stroke = Color3.fromRGB(16, 17, 26),
	text = Color3.fromRGB(245, 246, 255),
	muted = Color3.fromRGB(170, 176, 204),
	gold = Color3.fromRGB(255, 205, 66),
	green = Color3.fromRGB(92, 214, 122),
	red = Color3.fromRGB(255, 96, 96),
	blue = Color3.fromRGB(86, 164, 255),
	locked = Color3.fromRGB(86, 90, 112),
}

function Ui.make(class: string, props: { [string]: any }, children: { Instance }?): any
	local object = Instance.new(class)
	for key, value in props do
		if key ~= "Parent" then
			(object :: any)[key] = value
		end
	end
	for _, child in children or {} do
		child.Parent = object
	end
	object.Parent = props.Parent
	return object
end

function Ui.round(radius: number?): UICorner
	return Ui.make("UICorner", { CornerRadius = UDim.new(0, radius or 12) })
end

function Ui.stroke(thickness: number?, color: Color3?): UIStroke
	return Ui.make("UIStroke", {
		Thickness = thickness or 3,
		Color = color or Ui.Colors.stroke,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

function Ui.text(props: { [string]: any }): TextLabel
	local base: { [string]: any } = {
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextColor3 = Ui.Colors.text,
		TextSize = 20,
		TextWrapped = true,
	}
	for key, value in props do
		base[key] = value
	end
	return Ui.make("TextLabel", base)
end

function Ui.card(props: { [string]: any }): Frame
	local base: { [string]: any } = { BackgroundColor3 = Ui.Colors.panel, BorderSizePixel = 0 }
	for key, value in props do
		base[key] = value
	end
	return Ui.make("Frame", base, { Ui.round(), Ui.stroke() })
end

function Ui.button(props: { [string]: any }, onClick: () -> ()): TextButton
	local base: { [string]: any } = {
		BackgroundColor3 = Ui.Colors.green,
		BorderSizePixel = 0,
		Font = Enum.Font.FredokaOne,
		TextColor3 = Ui.Colors.text,
		TextSize = 20,
		TextStrokeTransparency = 0.5,
		AutoButtonColor = true,
	}
	for key, value in props do
		base[key] = value
	end
	local button = Ui.make("TextButton", base, { Ui.round(10), Ui.stroke(2) })
	button.Activated:Connect(onClick)
	return button
end

function Ui.number(n: number): string
	local text = tostring(math.floor(n + 0.5))
	while true do
		local replaced, count = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
		text = replaced
		if count == 0 then
			return text
		end
	end
end

return Ui
