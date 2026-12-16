-- BuildBar: menu de construção (rolável na horizontal em telas estreitas) e barra de ação
-- (girar / confirmar / cancelar) com o custo e a validação do item em pré-visualização.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Format = require(Shared:WaitForChild("Format"))

local Theme = require(script.Parent:WaitForChild("Theme"))

local BuildBar = {}

local C = Theme.Colors
local New = Theme.New
local DEFS = Config.Buildings.Types
local BTN_W, BTN_H, GAP, BAR_H, ACTION_H = 74, 60, 4, 70, 40

function BuildBar:Init(app, hud)
	self.App = app
	self.Hud = hud
	self.Buttons = {}
	self.IsMayor = false

	self.Bar = hud:Scaled(Theme.Panel({
		Name = "BuildBar",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -8),
		Size = UDim2.fromOffset(600, BAR_H),
		Parent = hud.Gui,
	}))
	self.Scroll = New("ScrollingFrame", {
		Name = "Items",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(6, 5),
		Size = UDim2.new(1, -12, 1, -10),
		ScrollingDirection = Enum.ScrollingDirection.X,
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		CanvasSize = UDim2.new(),
		ScrollBarThickness = 3,
		ElasticBehavior = Enum.ElasticBehavior.Always,
		Parent = self.Bar,
	}, {
		New("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, GAP),
			VerticalAlignment = Enum.VerticalAlignment.Center,
		}),
	})

	self:_button("select", nil, "🔍", "Selecionar", nil, true)
	self:_button("road", "Road", DEFS.Road.Icon, DEFS.Road.ShortName, DEFS.Road.Cost, false)
	for _, typeId in ipairs(Config.Buildings.Order) do
		local def = DEFS[typeId]
		if typeId ~= "Road" and def.Buildable then
			self:_button("build", typeId, def.Icon, def.ShortName or def.Name, def.Cost, false)
		end
	end
	self:_button("demolish", nil, "🧨", "Demolir", nil, false)
	self:_button("camera", nil, "📷", "3ª pessoa", nil, true)

	self.Spectator = Theme.Label({
		Name = "Spectator",
		Text = "👀 Espectador",
		TextSize = 12,
		TextColor3 = C.Muted,
		Size = UDim2.fromOffset(90, BTN_H),
		LayoutOrder = 999,
		Visible = false,
		Parent = self.Scroll,
	})

	-- Barra de ação
	self.Action = hud:Scaled(Theme.Panel({
		Name = "ActionBar",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -90),
		Size = UDim2.fromOffset(520, ACTION_H),
		Visible = false,
		Parent = hud.Gui,
	}))
	self.ActionText = Theme.Label({
		Name = "Status",
		Text = "",
		TextSize = 13,
		Font = Theme.FontBold,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.new(1, -150, 1, 0),
		Parent = self.Action,
	})
	local holder = New("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0),
		Size = UDim2.fromOffset(132, 32),
		Parent = self.Action,
	}, {
		New("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 4),
		}),
	})
	local build = app.Build
	self.RotateBtn = Theme.Button({ Text = "⟳", TextSize = 18, Size = UDim2.fromOffset(40, 32), LayoutOrder = 1, Parent = holder })
	self.ConfirmBtn = Theme.Button({ Text = "✓", TextSize = 18, BackgroundColor3 = Color3.fromRGB(40, 140, 80), Size = UDim2.fromOffset(40, 32), LayoutOrder = 2, Parent = holder })
	self.CancelBtn = Theme.Button({ Text = "✕", TextSize = 16, BackgroundColor3 = Color3.fromRGB(150, 50, 50), Size = UDim2.fromOffset(40, 32), LayoutOrder = 3, Parent = holder })
	self.RotateBtn.Activated:Connect(function()
		build:Rotate()
	end)
	self.ConfirmBtn.Activated:Connect(function()
		build:Confirm()
	end)
	self.CancelBtn.Activated:Connect(function()
		build:Cancel()
	end)
end

function BuildBar:_button(tool, typeId, icon, name, cost, spectatorOk)
	local btn = New("TextButton", {
		Name = typeId or tool,
		Text = "",
		AutoButtonColor = true,
		BackgroundColor3 = C.PanelAlt,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(BTN_W, BTN_H),
		LayoutOrder = #self.Buttons + 1,
		Parent = self.Scroll,
	}, { Theme.Corner(8) })
	Theme.Label({ Text = icon, TextSize = 20, Position = UDim2.fromOffset(0, 3), Size = UDim2.new(1, 0, 0, 24), Parent = btn })
	local nameLabel = Theme.Label({ Name = "NameLabel", Text = name, TextSize = 11, Font = Theme.FontBold, Position = UDim2.fromOffset(2, 27), Size = UDim2.new(1, -4, 0, 14), TextTruncate = Enum.TextTruncate.AtEnd, Parent = btn })
	local costLabel = nil
	if cost then
		costLabel = Theme.Label({ Text = Format.Money(cost), TextSize = 10, TextColor3 = C.Good, Position = UDim2.fromOffset(2, 42), Size = UDim2.new(1, -4, 0, 13), Parent = btn })
	end
	local entry = { Button = btn, Tool = tool, Type = typeId, Cost = cost, CostLabel = costLabel, NameLabel = nameLabel, SpectatorOk = spectatorOk }
	table.insert(self.Buttons, entry)

	btn.Activated:Connect(function()
		local camera = self.App.Camera
		if tool == "camera" then
			camera:Toggle()
			return
		end
		if camera.Mode ~= "aerial" then
			camera:SetMode("aerial")
		end
		local build = self.App.Build
		if build.Tool == tool and build.BuildType == typeId and tool ~= "select" then
			build:SetTool("select")
		else
			build:SetTool(tool, typeId)
		end
	end)
	return entry
end

function BuildBar:SetRole(isMayor)
	self.IsMayor = isMayor
	for _, e in ipairs(self.Buttons) do
		e.Button.Visible = isMayor or e.SpectatorOk
	end
	self.Spectator.Visible = not isMayor
	if not isMayor then
		self.App.Build:SetTool("select")
	end
end

function BuildBar:Refresh()
	local build = self.App.Build
	local balance = self.App.Mirror:GetBalance()
	for _, e in ipairs(self.Buttons) do
		local active = (e.Tool == build.Tool) and (e.Type == build.BuildType or e.Tool ~= "build")
		if e.Tool == "camera" then
			active = self.App.Camera.Mode ~= "aerial"
			e.NameLabel.Text = active and "Vista aérea" or "3ª pessoa"
		end
		e.Button.BackgroundColor3 = active and C.Selected or C.PanelAlt
		if e.CostLabel then
			e.CostLabel.TextColor3 = balance >= e.Cost and C.Good or C.Bad
		end
	end

	local showAction = build.Tool ~= "select"
	self.Action.Visible = showAction
	if showAction then
		self.ActionText.Text = build.Status.Text
		self.ActionText.TextColor3 = build.Status.Valid and C.Text or C.Bad
		self.RotateBtn.Visible = build.Tool == "build"
		local needsConfirm = build.Pending or (build.Tool == "road" and build.RoadStart ~= nil)
		self.ConfirmBtn.Visible = needsConfirm
	end
	if self._lastActionVisible ~= showAction then
		self._lastActionVisible = showAction
		self.Hud:Relayout()
	end
end

-- Posiciona a barra e retorna quantos pixels a parte inferior ocupa.
function BuildBar:Layout(W, _H, s, margin)
	local visible = 0
	for _, e in ipairs(self.Buttons) do
		if e.Button.Visible then
			visible += 1
		end
	end
	if self.Spectator.Visible then
		visible += 1.25
	end
	local content = visible * (BTN_W + GAP) - GAP + 12
	self.Bar.Size = UDim2.fromOffset(math.min(content, W - 2 * margin), BAR_H)
	self.Bar.Position = UDim2.new(0.5, 0, 1, -margin)
	local used = margin + BAR_H * s
	if self.Action.Visible then
		self.Action.Size = UDim2.fromOffset(math.min(W - 2 * margin, 560), ACTION_H)
		self.Action.Position = UDim2.new(0.5, 0, 1, -(used + 6))
		used += 6 + ACTION_H * s
	end
	return used
end

function BuildBar:Start()
	local build = self.App.Build
	build:OnChanged(function()
		self:Refresh()
	end)
	self.App.Camera:OnModeChanged(function()
		self:Refresh()
	end)
	self.App.Mirror:On("Stats", function()
		self:Refresh()
	end)
	self:Refresh()
end

return BuildBar
