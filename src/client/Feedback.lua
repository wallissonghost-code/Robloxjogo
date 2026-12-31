-- Moedas e sorte no topo, avisos e o cartão do que foi pescado.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rods = require(Shared:WaitForChild("Rods"))
local format = require(Shared:WaitForChild("Format"))
local Ui = require(script.Parent.Ui)
local Icon = require(script.Parent.Icon)

local Feedback = {}

local function comma(n: number): string
	return (string.gsub(tostring(n), "%.", ","))
end

function Feedback.new(gui: ScreenGui)
	local self = {}

	local top = Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 6),
		Size = UDim2.fromOffset(212, 30),
	}, gui)
	local function pill(x: number, icon: string): TextLabel
		local frame = Ui.frame({
			Position = UDim2.fromOffset(x, 0),
			Size = UDim2.fromOffset(103, 30),
			BackgroundColor3 = Ui.color.base,
			BackgroundTransparency = Ui.BAR_TRANSPARENCY,
		}, top)
		Ui.round(frame, 10)
		Ui.outline(frame)
		Icon.new(icon, { Position = UDim2.fromOffset(8, 6), Size = UDim2.fromOffset(18, 18) }, frame)
		return Ui.label({
			Position = UDim2.fromOffset(31, 0),
			Size = UDim2.new(1, -37, 1, 0),
			Font = Ui.BOLD,
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, frame)
	end
	local coins = pill(0, "coin")
	local luck = pill(109, "luck")

	function self.render(state: any)
		coins.Text = format(state.coins)
		luck.Text = comma(Rods.byId[state.equipped].luck) .. "x"
	end
	function self.setTopVisible(visible: boolean)
		top.Visible = visible
	end

	local toast = Ui.label({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 44),
		Size = UDim2.new(1, -32, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Ui.color.base,
		BackgroundTransparency = Ui.PANEL_TRANSPARENCY,
		TextWrapped = true,
		Visible = false,
		ZIndex = 20,
	}, gui)
	Ui.new("UISizeConstraint", { MaxSize = Vector2.new(340, 200) }, toast)
	Ui.new("UIPadding", {
		PaddingTop = UDim.new(0, 9),
		PaddingBottom = UDim.new(0, 9),
		PaddingLeft = UDim.new(0, 12),
		PaddingRight = UDim.new(0, 12),
	}, toast)
	Ui.round(toast, 10)
	Ui.outline(toast)
	local toastTurn = 0
	function self.toast(text: string)
		toastTurn += 1
		local turn = toastTurn
		toast.Text = text
		toast.Visible = true
		task.delay(if top.Visible then 3.2 else 1.6, function() -- mais curto com janela aberta
			if turn == toastTurn then
				toast.Visible = false
			end
		end)
	end

	local card = Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 92),
		Size = UDim2.fromOffset(252, 84),
		BackgroundColor3 = Ui.color.base,
		BackgroundTransparency = Ui.PANEL_TRANSPARENCY,
		Visible = false,
		ZIndex = 9,
	}, gui)
	Ui.round(card, 14)
	local cardStroke = Ui.outline(card)
	local picture = Ui.frame({ Position = UDim2.fromOffset(14, 14), Size = UDim2.fromOffset(56, 56) }, card)
	local function line(y: number, props: { [string]: any }): TextLabel
		props.Position = UDim2.fromOffset(84, y)
		props.Size = UDim2.new(1, -94, 0, 18)
		props.TextXAlignment = Enum.TextXAlignment.Left
		props.TextTruncate = Enum.TextTruncate.AtEnd
		return Ui.label(props, card)
	end
	local name = line(12, { Font = Ui.BOLD, TextSize = 15 })
	local rarity = line(32, { TextSize = 13 })
	local value = line(53, { TextSize = 13 })
	value.Position = UDim2.fromOffset(103, 53)
	Icon.new("coin", { Position = UDim2.fromOffset(84, 55), Size = UDim2.fromOffset(14, 14) }, card)
	local cardTurn = 0
	function self.showCatch(catch: any, isNew: boolean)
		cardTurn += 1
		local turn = cardTurn
		local color = Color3.fromRGB(catch.color[1], catch.color[2], catch.color[3])
		cardStroke.Color = color
		cardStroke.Transparency = 0.3
		picture:ClearAllChildren()
		Icon.new(catch.id, { Size = UDim2.fromScale(1, 1) }, picture)
		name.Text = catch.name
		rarity.Text = catch.rarity .. (if isNew then "  -  Novo!" else "")
		rarity.TextColor3 = color
		value.Text = `{format(catch.value)}   {comma(catch.kg)} kg`
		card.Visible = true
		card.Position = UDim2.new(0.5, 0, 0, 104)
		Ui.tween(card, { Position = UDim2.new(0.5, 0, 0, 92) })
		task.delay(2.6, function()
			if turn == cardTurn then
				card.Visible = false
			end
		end)
	end
	function self.hideCatch()
		card.Visible = false
	end

	return self
end

return Feedback
