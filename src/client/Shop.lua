-- Loja do Seu Tião: vender os pescados e comprar ou equipar varas.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rods = require(Shared:WaitForChild("Rods"))
local Items = require(Shared:WaitForChild("Items"))
local format = require(Shared:WaitForChild("Format"))
local Ui = require(script.Parent.Ui)
local Icon = require(script.Parent.Icon)
local Panel = require(script.Parent.Panel)
local Layout = require(script.Parent.Layout)

local Shop = {}

export type Callbacks = { rod: (string, boolean) -> (), sell: () -> (), close: () -> () }

function Shop.new(gui: ScreenGui, callbacks: Callbacks)
	local panel = Panel.new(gui, "Loja do Tião", callbacks.close, 22)
	local self = { panel = panel }
	local state: any = nil

	local sell = Ui.button({
		Name = "Vender",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -56, 0, 6),
		Size = UDim2.fromOffset(146, 40),
		TextSize = 13,
	}, panel.frame, callbacks.sell)
	Ui.round(sell, 10)

	local wallet = Ui.frame({ Position = UDim2.fromOffset(16, 28), Size = UDim2.fromOffset(130, 18) }, panel.frame)
	Icon.new("coin", { Position = UDim2.fromOffset(0, 1), Size = UDim2.fromOffset(16, 16) }, wallet)
	local coins = Ui.label({
		Position = UDim2.fromOffset(22, 0),
		Size = UDim2.new(1, -22, 1, 0),
		TextSize = 13,
		Font = Ui.BOLD,
		TextColor3 = Ui.color.gold,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, wallet)

	local scroll = Panel.grid(panel.frame, {
		Position = UDim2.fromOffset(10, 52),
		Size = UDim2.new(1, -20, 1, -58),
	}, Vector2.new(136, 146))

	local buttons: { [string]: TextButton } = {}
	for i, rod in Rods.list do
		local key = "rod:" .. rod.id
		local card = Ui.frame({ LayoutOrder = i, BackgroundColor3 = Ui.color.raised, BackgroundTransparency = 0.45 }, scroll)
		Ui.round(card, 11)
		Ui.outline(card)
		Icon.item(key, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(46, 46) }, card)
		Ui.label({
			Position = UDim2.fromOffset(4, 57),
			Size = UDim2.new(1, -8, 0, 16),
			Font = Ui.BOLD,
			Text = rod.name,
			TextSize = 12,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, card)
		Ui.label({
			Position = UDim2.fromOffset(4, 74),
			Size = UDim2.new(1, -8, 0, 14),
			Text = (Items.get(key) :: Items.Item).detail,
			TextSize = 12,
			TextColor3 = Color3.fromRGB(140, 220, 160),
		}, card)
		Ui.label({
			Position = UDim2.fromOffset(4, 90),
			Size = UDim2.new(1, -8, 0, 14),
			Text = if rod.price == 0 then "Grátis" else `{format(rod.price)} moedas`,
			TextSize = 12,
			TextColor3 = Ui.color.gold,
		}, card)
		local button = Ui.button({
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 8, 1, -8),
			Size = UDim2.new(1, -16, 0, 32),
			TextSize = 13,
		}, card, function()
			if state then
				callbacks.rod(rod.id, state.owned[rod.id] == true)
			end
		end)
		Ui.round(button, 8)
		buttons[rod.id] = button
	end

	function self.render(newState: any)
		state = newState
		coins.Text = format(state.coins)
		local hasFish = state.bagCount > 0
		sell.Text = if hasFish then `Vender por {format(state.bagValue)}` else "Mochila vazia"
		sell.BackgroundColor3 = if hasFish then Ui.color.green else Ui.color.raised
		for _, rod in Rods.list do
			local button = buttons[rod.id]
			if state.held == "rod:" .. rod.id then
				button.Text, button.BackgroundColor3 = "Equipada", Ui.color.raised
			elseif state.owned[rod.id] then
				button.Text, button.BackgroundColor3 = "Equipar", Ui.color.accentDark
			elseif state.coins >= rod.price then
				button.Text, button.BackgroundColor3 = "Comprar", Ui.color.green
			else
				button.Text, button.BackgroundColor3 = "Falta moeda", Ui.color.raised
			end
		end
	end

	function self.layout(result: Layout.Result)
		panel.layout(result)
	end

	return self
end

return Shop
