-- Janela usada pela mochila e pela loja: título, botão de fechar e transição.
local Ui = require(script.Parent.Ui)
local Icon = require(script.Parent.Icon)
local Layout = require(script.Parent.Layout)

local Panel = {}

-- titleHeight menor deixa espaço para uma segunda linha no cabeçalho.
function Panel.new(gui: ScreenGui, title: string, onClose: () -> (), titleHeight: number?)
	local frame = Ui.frame({
		Name = title,
		Active = true, -- toques na janela não movem a câmera
		BackgroundColor3 = Ui.color.base,
		BackgroundTransparency = Ui.PANEL_TRANSPARENCY,
		Visible = false,
		ZIndex = 10,
	}, gui)
	Ui.round(frame, 14)
	Ui.outline(frame)
	Ui.label({
		Position = UDim2.fromOffset(16, 6),
		Size = UDim2.fromOffset(130, titleHeight or 40),
		Font = Ui.BOLD,
		Text = title,
		TextSize = 17,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, frame)
	local close = Ui.button({
		Name = "Fechar",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, 6),
		Size = UDim2.fromOffset(40, 40),
		BackgroundTransparency = 0.5,
	}, frame, onClose)
	Ui.round(close, 10)
	Icon.new("close", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(20, 20),
	}, close, Ui.color.text)

	local self = { frame = frame, open = false }
	local home = UDim2.new()

	function self.layout(result: Layout.Result)
		local r = result.panel
		home = UDim2.fromOffset(r.x, r.y)
		frame.Position = home
		frame.Size = UDim2.fromOffset(r.w, r.h)
	end

	function self.setOpen(open: boolean)
		if open == self.open then
			return
		end
		self.open = open
		frame.Visible = open
		if open then
			frame.Position = home + UDim2.fromOffset(0, 10)
			Ui.tween(frame, { Position = home })
		end
	end

	return self
end

-- Lista rolável em grade.
function Panel.grid(parent: Instance, props: { [string]: any }, cell: Vector2): ScrollingFrame
	local scroll = Ui.new("ScrollingFrame", {
		BackgroundTransparency = 1,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = Ui.color.muted,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
	}, nil)
	for key, value in props do
		scroll[key] = value
	end
	scroll.Parent = parent
	Ui.new("UIPadding", {
		PaddingTop = UDim.new(0, 2),
		PaddingBottom = UDim.new(0, 4),
		PaddingLeft = UDim.new(0, 2),
		PaddingRight = UDim.new(0, 6),
	}, scroll)
	Ui.new("UIGridLayout", {
		CellSize = UDim2.fromOffset(cell.X, cell.Y),
		CellPadding = UDim2.fromOffset(8, 8),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, scroll)
	return scroll
end

return Panel
