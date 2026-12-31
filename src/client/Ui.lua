-- Cores e peças básicas usadas por toda a interface.
local TweenService = game:GetService("TweenService")

local Ui = {}

Ui.color = {
	base = Color3.fromRGB(15, 19, 26),
	raised = Color3.fromRGB(38, 46, 58),
	line = Color3.fromRGB(255, 255, 255),
	text = Color3.fromRGB(240, 244, 248),
	muted = Color3.fromRGB(166, 178, 192),
	accent = Color3.fromRGB(96, 178, 255),
	accentDark = Color3.fromRGB(33, 104, 176),
	green = Color3.fromRGB(36, 128, 78),
	gold = Color3.fromRGB(245, 196, 81),
	bite = Color3.fromRGB(214, 92, 38),
}
Ui.PANEL_TRANSPARENCY = 0.14
Ui.BAR_TRANSPARENCY = 0.35
Ui.LINE_TRANSPARENCY = 0.86
Ui.MEDIUM = Enum.Font.GothamMedium
Ui.BOLD = Enum.Font.GothamBold
Ui.fast = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

function Ui.new(class: string, props: { [string]: any }, parent: Instance?): any
	local object = Instance.new(class) :: any
	if object:IsA("GuiObject") then
		object.BorderSizePixel = 0
	end
	for key, value in props do
		object[key] = value
	end
	object.Parent = parent
	return object
end

function Ui.tween(object: Instance, props: { [string]: any }, info: TweenInfo?)
	-- uma animação com problema nunca pode derrubar a interface
	local ok, problem = pcall(function()
		TweenService:Create(object, info or Ui.fast, props):Play()
	end)
	if not ok then
		warn("[Interface]", problem)
	end
end

function Ui.round(object: Instance, radius: number)
	Ui.new("UICorner", { CornerRadius = UDim.new(0, radius) }, object)
end

function Ui.outline(object: Instance): UIStroke
	return Ui.new("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Ui.color.line,
		Transparency = Ui.LINE_TRANSPARENCY,
		Thickness = 1,
	}, object)
end

function Ui.frame(props: { [string]: any }, parent: Instance?): Frame
	local object = Ui.new("Frame", { BackgroundTransparency = 1 }, nil)
	for key, value in props do
		object[key] = value
	end
	object.Parent = parent
	return object
end

function Ui.label(props: { [string]: any }, parent: Instance): TextLabel
	local object = Ui.new("TextLabel", {
		BackgroundTransparency = 1,
		Font = Ui.MEDIUM,
		TextColor3 = Ui.color.text,
		TextSize = 14,
	}, nil)
	for key, value in props do
		object[key] = value
	end
	object.Parent = parent
	return object
end

function Ui.button(props: { [string]: any }, parent: Instance, onPress: () -> ()): TextButton
	local object = Ui.new("TextButton", {
		AutoButtonColor = false,
		BackgroundColor3 = Ui.color.raised,
		Font = Ui.BOLD,
		Text = "",
		TextColor3 = Ui.color.text,
		TextSize = 14,
	}, nil)
	for key, value in props do
		object[key] = value
	end
	object.Parent = parent
	object.Activated:Connect(onPress)
	return object
end

return Ui
