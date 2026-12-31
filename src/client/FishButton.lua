-- Botão contextual de pesca. Modos: hidden, ready, waiting (linha na água) e bite (fisgou).
local TweenService = game:GetService("TweenService")

local Ui = require(script.Parent.Ui)
local Icon = require(script.Parent.Icon)
local Layout = require(script.Parent.Layout)

local FishButton = {}

local FADE = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

export type Callbacks = { press: () -> (), cancel: () -> () }

function FishButton.new(gui: ScreenGui, callbacks: Callbacks)
	local mode = "hidden"
	local homes = { main = UDim2.new(), cancel = UDim2.new() }

	local function round(name: string, onPress: () -> ())
		local button = Ui.button({
			Name = name,
			BackgroundColor3 = Ui.color.base,
			BackgroundTransparency = 1,
			Visible = false,
			ZIndex = 14,
		}, gui, onPress)
		Ui.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, button)
		local stroke = Ui.outline(button)
		stroke.Transparency = 1
		return button, stroke
	end

	local main, mainStroke = round("BotaoPesca", function()
		if mode ~= "hidden" then
			callbacks.press()
		end
	end)
	local caption = Ui.label({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -8),
		Size = UDim2.new(1, -8, 0, 11),
		Font = Ui.BOLD,
		TextSize = 10,
		TextTransparency = 1,
	}, main)
	local iconProps = { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.15), Size = UDim2.fromScale(0.48, 0.48) }
	local fishIcon = Icon.new("fishing", iconProps, main)
	local pullIcon = Icon.new("pull", iconProps, main)

	local cancel, cancelStroke = round("CancelarPesca", callbacks.cancel)
	local cancelIcon = Icon.new("close", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.44, 0.44),
	}, cancel, Ui.color.text)

	local turns = { main = 0, cancel = 0 }
	local shown = { main = false, cancel = false }
	-- Aparece subindo um pouco; some descendo.
	local function show(name: "main" | "cancel", button: GuiObject, stroke: UIStroke, on: boolean)
		if shown[name] == on then
			return
		end
		shown[name] = on
		turns[name] += 1
		local turn = turns[name]
		if on then
			button.Visible = true
			button.Position = homes[name] + UDim2.fromOffset(0, 8)
		else
			task.delay(FADE.Time, function()
				if turn == turns[name] then
					button.Visible = false
				end
			end)
		end
		Ui.tween(button, {
			BackgroundTransparency = if on then 0.22 else 1,
			Position = homes[name] + UDim2.fromOffset(0, if on then 0 else 8),
		}, FADE)
		Ui.tween(stroke, { Transparency = if on then 0.7 else 1 }, FADE)
	end

	local pulse: Tween? = nil
	local captions = { ready = "Pescar", waiting = "Aguarde", bite = "Puxe!" }

	local self = {}

	function self.setMode(newMode: string)
		if newMode == mode then
			return
		end
		mode = newMode
		if pulse then
			pulse:Cancel()
			pulse = nil
		end
		local visible, bite = mode ~= "hidden", mode == "bite"
		show("main", main, mainStroke, visible)
		show("cancel", cancel, cancelStroke, mode == "waiting" or bite)
		cancelIcon:fade(if mode == "waiting" or bite then 0 else 1, FADE)
		fishIcon:fade(if mode == "ready" then 0 elseif mode == "waiting" then 0.45 else 1, FADE)
		pullIcon:fade(if bite then 0 else 1, FADE)
		Ui.tween(caption, { TextTransparency = if visible then 0 else 1 }, FADE)
		caption.Text = captions[mode] or caption.Text
		if visible then
			Ui.tween(main, { BackgroundColor3 = if bite then Ui.color.bite else Ui.color.base }, FADE)
			mainStroke.Color = if bite then Ui.color.line else Ui.color.accent
			mainStroke.Thickness = if bite then 2 else 1.5
			Ui.tween(mainStroke, { Transparency = 0.7 }, FADE)
		end
		if mode == "waiting" or bite then
			local speed = if bite then 0.22 else 0.9
			local breathing = TweenService:Create(
				mainStroke,
				TweenInfo.new(speed, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
				{ Transparency = 0.1, Thickness = if bite then 5 else 2 }
			)
			breathing:Play()
			pulse = breathing
		end
	end

	function self.mode(): string
		return mode
	end

	function self.layout(result: Layout.Result)
		for name, button in { main = main, cancel = cancel } :: { [string]: GuiObject } do
			local r = if name == "main" then result.fish else result.cancel
			homes[name] = UDim2.fromOffset(r.x, r.y)
			button.Position = homes[name]
			button.Size = UDim2.fromOffset(r.w, r.h)
		end
	end

	-- começa invisível
	for _, icon in { fishIcon, pullIcon, cancelIcon } do
		icon:fade(1, TweenInfo.new(0))
	end
	return self
end

return FishButton
