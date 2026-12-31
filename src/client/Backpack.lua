-- Mochila: mostra o que o jogador possui e organiza os 5 slots.
-- Toque em um item e depois em um slot da hotbar para colocá-lo ali.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared:WaitForChild("Items"))
local Rods = require(Shared:WaitForChild("Rods"))
local Catches = require(Shared:WaitForChild("Catches"))
local Ui = require(script.Parent.Ui)
local Icon = require(script.Parent.Icon)
local Panel = require(script.Parent.Panel)
local Layout = require(script.Parent.Layout)

local Backpack = {}

local LEGACY = "antigos" -- peixes de antes da mochila, guardados só como total

export type Callbacks = { hold: (string) -> (), unassign: (number) -> (), close: () -> () }

function Backpack.new(gui: ScreenGui, callbacks: Callbacks)
	local panel = Panel.new(gui, "Mochila", callbacks.close)
	local self = { panel = panel, selected = nil :: string? }
	local state: any = nil
	local tab = "rod"
	local cards: { [string]: any } = {}

	local tabs = {}
	local tabRow = Ui.frame({ Position = UDim2.fromOffset(104, 9), Size = UDim2.new(1, -160, 0, 34) }, panel.frame)
	Ui.new("UISizeConstraint", { MaxSize = Vector2.new(260, 34) }, tabRow)

	local scroll = Panel.grid(panel.frame, {
		Position = UDim2.fromOffset(10, 49),
		Size = UDim2.new(1, -20, 1, -100),
	}, Vector2.new(92, 100))
	local empty = Ui.label({
		Position = UDim2.fromOffset(20, 52),
		Size = UDim2.new(1, -40, 1, -112),
		Text = "Nada por aqui ainda. O que você pescar aparece nesta aba.",
		TextColor3 = Ui.color.muted,
		TextWrapped = true,
		Visible = false,
	}, panel.frame)

	local footer = Ui.frame({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 8, 1, -6),
		Size = UDim2.new(1, -16, 0, 42),
		BackgroundColor3 = Ui.color.raised,
		BackgroundTransparency = 0.6,
	}, panel.frame)
	Ui.round(footer, 10)
	local title = Ui.label({
		Position = UDim2.fromOffset(12, 4),
		Size = UDim2.new(1, -204, 0, 18),
		Font = Ui.BOLD,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, footer)
	local detail = Ui.label({
		Position = UDim2.fromOffset(12, 22),
		Size = UDim2.new(1, -204, 0, 16),
		TextSize = 12,
		TextColor3 = Ui.color.muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, footer)

	local function slotOf(key: string): number?
		for i = 1, 5 do
			if state.slots[tostring(i)] == key then
				return i
			end
		end
		return nil
	end

	local hold = Ui.button({
		Name = "Equipar",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0),
		Size = UDim2.fromOffset(86, 34),
		BackgroundColor3 = Ui.color.accentDark,
	}, footer, function()
		if self.selected then
			callbacks.hold(self.selected)
		end
	end)
	Ui.round(hold, 9)
	local remove = Ui.button({
		Name = "Tirar",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -98, 0.5, 0),
		Size = UDim2.fromOffset(92, 34),
		Text = "Tirar do slot",
		TextSize = 12,
	}, footer, function()
		local slot = self.selected and slotOf(self.selected)
		if slot then
			callbacks.unassign(slot)
		end
	end)
	Ui.round(remove, 9)

	local function amountOf(key: string): number
		local item = Items.get(key)
		if key == LEGACY then
			return state.unlisted
		elseif not item then
			return 0
		elseif item.kind == "rod" then
			return if state.owned[item.id] then 1 else 0
		end
		return state.bag[item.id] or 0
	end

	local function visibleKeys(): { string }
		local keys = {}
		if tab == "rod" then
			for i = #Rods.list, 1, -1 do -- melhores primeiro
				if state.owned[Rods.list[i].id] then
					table.insert(keys, "rod:" .. Rods.list[i].id)
				end
			end
		else
			for i = #Catches.rarities, 1, -1 do -- mais raros primeiro
				for _, item in (Catches.items :: any)[Catches.rarities[i].id] do
					if state.bag[item.id] then
						table.insert(keys, "catch:" .. item.id)
					end
				end
			end
			if state.unlisted > 0 then
				table.insert(keys, LEGACY)
			end
		end
		return keys
	end

	local function createCard(key: string)
		local item = Items.get(key)
		local color = if item then Color3.fromRGB(item.color[1], item.color[2], item.color[3]) else Ui.color.muted
		local button = Ui.button({ Name = key, BackgroundTransparency = 0.45 }, scroll, function()
			if item then
				self.selected = if self.selected == key then nil else key
				self.render(state)
			end
		end)
		Ui.round(button, 10)
		local place = { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 9), Size = UDim2.fromOffset(42, 42) }
		if item then
			Icon.item(key, place, button)
		else
			Icon.new("lambari", place, button, Ui.color.muted, Ui.color.muted)
		end
		Ui.label({
			Position = UDim2.fromOffset(5, 53),
			Size = UDim2.new(1, -10, 0, 28),
			Text = if item then item.name else "Peixes antigos",
			TextSize = 12,
			TextWrapped = true,
		}, button)
		Ui.label({
			Position = UDim2.fromOffset(4, 82),
			Size = UDim2.new(1, -8, 0, 14),
			Text = if item then item.detail else "Só para vender",
			TextSize = 11,
			TextColor3 = color,
		}, button)
		local amount = Ui.label({
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -7, 0, 6),
			Size = UDim2.fromOffset(44, 14),
			Font = Ui.BOLD,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Right,
		}, button)
		local slot = Ui.label({
			Position = UDim2.fromOffset(6, 6),
			Size = UDim2.fromOffset(18, 18),
			BackgroundColor3 = Ui.color.accentDark,
			BackgroundTransparency = 0,
			Font = Ui.BOLD,
			TextSize = 11,
			Visible = false,
		}, button)
		Ui.round(slot, 5)
		return { button = button, amount = amount, slot = slot, stroke = Ui.outline(button) }
	end

	function self.render(newState: any)
		state = newState
		if not panel.open then
			return
		end
		if self.selected and amountOf(self.selected) == 0 then
			self.selected = nil
		end
		for id, object in tabs do
			object.BackgroundColor3 = if id == tab then Ui.color.accentDark else Ui.color.raised
			object.BackgroundTransparency = if id == tab then 0.1 else 0.6
		end

		local wanted = {}
		local keys = visibleKeys()
		for order, key in keys do
			wanted[key] = true
			local card = cards[key] or createCard(key)
			cards[key] = card
			card.button.LayoutOrder = order
			local amount, slot = amountOf(key), if key == LEGACY then nil else slotOf(key)
			card.amount.Text = if amount > 1 then "x" .. amount else ""
			card.slot.Visible = slot ~= nil
			card.slot.Text = tostring(slot or "")
			local on = self.selected == key
			card.stroke.Color = if on then Ui.color.accent else Ui.color.line
			card.stroke.Transparency = if on then 0 else Ui.LINE_TRANSPARENCY
			card.stroke.Thickness = if on then 2 else 1
		end
		for key, card in cards do
			if not wanted[key] then
				card.button:Destroy()
				cards[key] = nil
			end
		end
		empty.Visible = #keys == 0

		local item = Items.get(self.selected)
		hold.Visible = item ~= nil
		remove.Visible = item ~= nil and slotOf(item.key) ~= nil
		if item then
			title.Text = item.name
			detail.Text = "Toque em um slot"
			hold.Text = if state.held == item.key then "Guardar" else "Equipar"
			title.Size = UDim2.new(1, if remove.Visible then -210 else -112, 0, 18)
			detail.Size = UDim2.new(1, if remove.Visible then -210 else -112, 0, 16)
		else
			title.Text = "Organize sua hotbar"
			detail.Text = "Toque em um item e depois em um dos 5 slots"
			title.Size = UDim2.new(1, -24, 0, 18)
			detail.Size = UDim2.new(1, -24, 0, 16)
		end
	end

	for i, info in { { "rod", "Varas" }, { "catch", "Pescados" } } do
		local object = Ui.button({
			Name = info[2],
			Position = UDim2.new((i - 1) / 2, 3, 0, 0),
			Size = UDim2.new(0.5, -6, 1, 0),
			Text = info[2],
			TextSize = 13,
		}, tabRow, function()
			if tab ~= info[1] then
				tab = info[1]
				self.selected = nil
				scroll.CanvasPosition = Vector2.zero
				self.render(state)
			end
		end)
		Ui.round(object, 9)
		tabs[info[1]] = object
	end

	-- Escolhe um item pela hotbar, trocando de aba se precisar.
	function self.select(key: string)
		local item = Items.get(key)
		if item then
			tab = item.kind
			self.selected = key
			self.render(state)
		end
	end

	function self.setOpen(open: boolean)
		panel.setOpen(open)
		self.selected = nil
		if open and state then
			self.render(state)
		end
	end

	function self.layout(result: Layout.Result)
		panel.layout(result)
	end

	return self
end

return Backpack
