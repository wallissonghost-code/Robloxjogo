-- Hotbar: 5 slots e o botão da mochila.
local Ui = require(script.Parent.Ui)
local Icon = require(script.Parent.Icon)
local Layout = require(script.Parent.Layout)

local Hotbar = {}

local SLOTS = 5

export type Callbacks = { slot: (number) -> (), bag: () -> () }

function Hotbar.new(gui: ScreenGui, callbacks: Callbacks)
	local bar = Ui.frame({
		Name = "Hotbar",
		BackgroundColor3 = Ui.color.base,
		BackgroundTransparency = Ui.BAR_TRANSPARENCY,
		ZIndex = 12,
	}, gui)
	Ui.round(bar, 12)
	Ui.outline(bar)

	local function cell(name: string, onPress: () -> ())
		local button = Ui.button({ Name = name, BackgroundTransparency = 0.45 }, bar, onPress)
		Ui.round(button, 9)
		local holder = Ui.frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.66, 0.66),
		}, button)
		local hint = Ui.label({
			Position = UDim2.fromOffset(5, 3),
			Size = UDim2.fromOffset(12, 12),
			TextSize = 10,
			TextColor3 = Ui.color.muted,
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 3,
		}, button)
		local amount = Ui.label({
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -4, 1, -3),
			Size = UDim2.fromOffset(34, 12),
			Font = Ui.BOLD,
			Text = "",
			TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextStrokeColor3 = Ui.color.base,
			TextStrokeTransparency = 0.3,
			ZIndex = 3,
		}, button)
		return { button = button, holder = holder, hint = hint, amount = amount, stroke = Ui.outline(button), key = nil :: string? }
	end

	local cells = {}
	for i = 1, SLOTS do
		cells[i] = cell("Slot" .. i, function()
			callbacks.slot(i)
		end)
		cells[i].hint.Text = tostring(i)
	end
	local bag = cell("Mochila", callbacks.bag)
	bag.hint.Text = "B"
	bag.holder.Position = UDim2.fromScale(0.47, 0.44) -- deixa espaço para a quantidade
	Icon.new("backpack", { Size = UDim2.fromScale(1, 1) }, bag.holder)

	local self = {}

	local function highlight(target: any, on: boolean)
		Ui.tween(target.button, {
			BackgroundColor3 = if on then Ui.color.accentDark else Ui.color.raised,
			BackgroundTransparency = if on then 0.25 else 0.45,
		})
		Ui.tween(target.stroke, {
			Color = if on then Ui.color.accent else Ui.color.line,
			Transparency = if on then 0 else Ui.LINE_TRANSPARENCY,
			Thickness = if on then 2 else 1,
		})
		Ui.tween(target.holder, { Size = if on then UDim2.fromScale(0.74, 0.74) else UDim2.fromScale(0.66, 0.66) })
	end

	-- state vem do servidor; bagOpen destaca o botão da mochila.
	function self.render(state: any, bagOpen: boolean)
		for i, target in cells do
			local key = state.slots[tostring(i)]
			if target.key ~= key then
				target.key = key
				target.holder:ClearAllChildren()
				if key then
					Icon.item(key, { Size = UDim2.fromScale(1, 1) }, target.holder)
				end
			end
			local amount = if key and string.sub(key, 1, 6) == "catch:" then state.bag[string.sub(key, 7)] or 0 else 0
			target.amount.Text = if amount > 1 then tostring(amount) else ""
			highlight(target, key ~= nil and key == state.held)
		end
		bag.amount.Text = if state.bagCount > 999 then "999+" elseif state.bagCount > 0 then tostring(state.bagCount) else ""
		highlight(bag, bagOpen)
	end

	function self.layout(result: Layout.Result, showKeys: boolean)
		local r = result.hotbar
		bar.Position = UDim2.fromOffset(r.x, r.y)
		bar.Size = UDim2.fromOffset(r.w, r.h)
		for i = 1, SLOTS + 1 do
			local target = cells[i] or bag
			local x = result.pad + (i - 1) * (result.slot + result.gap) + (if i > SLOTS then result.split else 0)
			target.button.Position = UDim2.fromOffset(x, result.pad)
			target.button.Size = UDim2.fromOffset(result.slot, result.slot)
			target.hint.Visible = showKeys
		end
	end

	return self
end

return Hotbar
