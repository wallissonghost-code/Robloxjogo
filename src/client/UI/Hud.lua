-- Hud: interface compacta e responsiva (vertical e horizontal).
--   Topo: indicadores (saldo, população/meta, aprovação, energia, água, receitas, despesas,
--         data/hora, velocidade) + dica do prefeito.
--   Lateral: histórico de acontecimentos (recolhível).
--   Base: menu de construção + barra de ação; inspetor da construção selecionada.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local Format = require(Shared:WaitForChild("Format"))

local UI = script.Parent
local Theme = require(UI:WaitForChild("Theme"))
local BuildBar = require(UI:WaitForChild("BuildBar"))
local Inspector = require(UI:WaitForChild("Inspector"))
local DevPanel = require(UI:WaitForChild("DevPanel"))

local Hud = {}

local C = Theme.Colors
local New = Theme.New
local player = Players.LocalPlayer

local CHIP_W, CHIP_H, GAP = 100, 42, 4
local MONTH_DAYS = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }

local function isLeap(y)
	return (y % 4 == 0 and y % 100 ~= 0) or y % 400 == 0
end

-- minutos desde a meia-noite do dia inicial -> "dd/mm/aaaa", "hh:mm"
function Hud.FormatClock(minutes)
	minutes = math.max(0, math.floor(minutes))
	local days = minutes // 1440
	local rem = minutes % 1440
	local s = Config.Game.StartDate
	local y, m, d = s.Year, s.Month, s.Day + days
	while true do
		local len = MONTH_DAYS[m] + ((m == 2 and isLeap(y)) and 1 or 0)
		if d <= len then
			break
		end
		d -= len
		m += 1
		if m > 12 then
			m = 1
			y += 1
		end
	end
	return string.format("%02d/%02d/%04d", d, m, y), string.format("%02d:%02d", rem // 60, rem % 60), days + 1
end

function Hud:Init(app)
	self.App = app
	self.Scale = 1
	self.LogCollapsed = false
	self.Gui = New("ScreenGui", {
		Name = "CityHud",
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = player:WaitForChild("PlayerGui"),
	})
	self.Scales = {}
	self:_buildTop()
	self:_buildLog()
	self:_buildToast()
	BuildBar:Init(app, self)
	Inspector:Init(app, self)
	DevPanel:Init(app, self)
end

-- Cada painel tem seu próprio UIScale (a escala parte do AnchorPoint do painel).
function Hud:Scaled(frame)
	local scale = New("UIScale", { Scale = self.Scale, Parent = frame })
	table.insert(self.Scales, scale)
	return frame
end

-- ------------------------------------------------------------ indicadores
function Hud:_chip(name, caption, clickable)
	local chip = New("TextButton", {
		Name = name,
		Text = "",
		AutoButtonColor = clickable == true,
		BackgroundColor3 = C.PanelAlt,
		BackgroundTransparency = 0.05,
		BorderSizePixel = 0,
		LayoutOrder = #self.Chips + 1,
		Parent = self.ChipHolder,
	}, { Theme.Corner(8) })
	local cap = Theme.Label({
		Name = "Caption",
		Text = caption,
		TextSize = 11,
		TextColor3 = C.Muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(8, 4),
		Size = UDim2.new(1, -12, 0, 14),
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = chip,
	})
	local value = Theme.Label({
		Name = "Value",
		Text = "—",
		Font = Theme.FontBold,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(8, 19),
		Size = UDim2.new(1, -12, 0, 18),
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = chip,
	})
	local entry = { Frame = chip, Caption = cap, Value = value }
	table.insert(self.Chips, entry)
	self.ChipByName[name] = entry
	return entry
end

function Hud:_buildTop()
	self.Top = self:Scaled(Theme.Panel({
		Name = "TopBar",
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.fromOffset(8, 8),
		Size = UDim2.fromOffset(400, 60),
		Parent = self.Gui,
	}))
	self.ChipHolder = New("Frame", {
		Name = "Chips",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(6, 6),
		Size = UDim2.new(1, -12, 1, -34),
		Parent = self.Top,
	}, {
		New("UIGridLayout", {
			CellSize = UDim2.fromOffset(CHIP_W, CHIP_H),
			CellPadding = UDim2.fromOffset(GAP, GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
			FillDirection = Enum.FillDirection.Horizontal,
		}),
	})
	self.Chips = {}
	self.ChipByName = {}
	self:_chip("Balance", "💰 Saldo")
	self:_chip("Population", "👥 População")
	self:_chip("Approval", "🙂 Aprovação")
	self:_chip("Power", "⚡ Energia")
	self:_chip("Water", "💧 Água")
	self:_chip("Income", "📈 Receita/dia")
	self:_chip("Expense", "📉 Despesa/dia")
	self:_chip("Clock", "📅 —")
	local speed = self:_chip("Speed", "⏩ Velocidade", true)
	speed.Frame.Activated:Connect(function()
		self:_cycleSpeed()
	end)

	self.Advice = Theme.Label({
		Name = "Advice",
		Text = "",
		TextSize = 12,
		TextColor3 = C.Warn,
		TextXAlignment = Enum.TextXAlignment.Left,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 10, 1, -5),
		Size = UDim2.new(1, -20, 0, 18),
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = self.Top,
	})
end

function Hud:_cycleSpeed()
	if not self.App.IsMayor then
		self:Toast("Apenas o prefeito controla a velocidade", "bad")
		return
	end
	local stats = self.App.Mirror.Stats
	local n = #Config.Game.SpeedOptions
	local nextIndex = ((stats and stats.SpeedIndex or 1) % n) + 1
	task.spawn(function()
		local ok, result = pcall(function()
			return Net.Function("CityRequest"):InvokeServer("speed", { Index = nextIndex })
		end)
		if ok and type(result) == "table" and result.Message then
			self:Toast(result.Message, result.Ok and "info" or "bad")
		end
	end)
end

function Hud:_setChip(name, text, color)
	local chip = self.ChipByName[name]
	chip.Value.Text = text
	chip.Value.TextColor3 = color or C.Text
end

function Hud:UpdateStats(s)
	if not s then
		return
	end
	self:_setChip("Balance", Format.MoneyShort(s.Balance), s.Balance < 0 and C.Bad or C.Text)
	self:_setChip("Population", Format.Number(s.Population) .. " / " .. Format.Number(s.Goal), s.GoalReached and C.Goal or C.Text)
	local approval = math.floor(s.Approval + 0.5)
	self.ChipByName.Approval.Caption.Text = (approval >= 60 and "🙂" or approval >= 35 and "😐" or "😠") .. " Aprovação"
	self:_setChip("Approval", approval .. "%", approval >= 60 and C.Good or approval >= 35 and C.Warn or C.Bad)
	self:_setChip("Power", string.format("%d / %d", math.floor(s.PowerDemand + 0.5), math.floor(s.PowerSupply + 0.5)), s.PowerDemand > s.PowerSupply + 1e-6 and C.Bad or C.Text)
	self:_setChip("Water", string.format("%d / %d", math.floor(s.WaterDemand + 0.5), math.floor(s.WaterSupply + 0.5)), s.WaterDemand > s.WaterSupply + 1e-6 and C.Bad or C.Text)
	self:_setChip("Income", "+" .. Format.MoneyShort(s.IncomeDay), C.Good)
	self:_setChip("Expense", "-" .. Format.MoneyShort(s.ExpenseDay), C.Bad)
	self:_setChip("Speed", s.Speed == 0 and "⏸ Pausado" or (s.Speed .. "x"), s.Speed == 0 and C.Warn or C.Text)

	local advice = "💡 " .. (s.Advice or "")
	if s.Modifiers and #s.Modifiers > 0 then
		local parts = {}
		for _, m in ipairs(s.Modifiers) do
			table.insert(parts, string.format("%s (%dh)", m.Label, m.HoursLeft))
		end
		advice = advice .. "   ⏳ " .. table.concat(parts, " · ")
	end
	self.Advice.Text = advice

	if s.GoalReached and not self._goalShown then
		self._goalShown = true
		self:Toast("🏆 Meta de " .. Format.Number(s.Goal) .. " habitantes atingida!", "goal", 6)
	end
end

function Hud:_updateClock()
	local date, time = Hud.FormatClock(self.App.Mirror:GetClockMinutes())
	self.ChipByName.Clock.Caption.Text = "📅 " .. date
	self.ChipByName.Clock.Value.Text = time
end

-- ------------------------------------------------------------ histórico
function Hud:_buildLog()
	self.Log = self:Scaled(Theme.Panel({
		Name = "Log",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, 120),
		Size = UDim2.fromOffset(270, 150),
		ClipsDescendants = true,
		Parent = self.Gui,
	}))
	local header = Theme.Button({
		Name = "Header",
		Text = "📜 Histórico  ▾",
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(8, 2),
		Size = UDim2.new(1, -16, 0, 22),
		Parent = self.Log,
	})
	header.Activated:Connect(function()
		self.LogCollapsed = not self.LogCollapsed
		header.Text = self.LogCollapsed and "📜 Histórico  ▸" or "📜 Histórico  ▾"
		self:Relayout()
	end)
	self.LogList = New("Frame", {
		Name = "Entries",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(8, 26),
		Size = UDim2.new(1, -16, 1, -30),
		Parent = self.Log,
	}, {
		New("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) }),
	})
	self._logOrder = 0
end

local function escapeRich(text)
	text = string.gsub(text, "&", "&amp;")
	text = string.gsub(text, "<", "&lt;")
	text = string.gsub(text, ">", "&gt;")
	return text
end

function Hud:AddLog(entry)
	self._logOrder -= 1
	local _, time, day = Hud.FormatClock(entry.Minutes or 0)
	Theme.Label({
		Text = string.format("<font color=\"#96A2B6\">D%d %s</font>  %s", day, time, escapeRich(tostring(entry.Text))),
		RichText = true,
		TextSize = 12,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Theme.KindColor[entry.Kind] or C.Text,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 14),
		LayoutOrder = self._logOrder,
		Parent = self.LogList,
	})
	local labels = {}
	for _, child in ipairs(self.LogList:GetChildren()) do
		if child:IsA("TextLabel") then
			table.insert(labels, child)
		end
	end
	if #labels > 12 then
		table.sort(labels, function(a, b)
			return a.LayoutOrder > b.LayoutOrder
		end)
		for i = 1, #labels - 12 do
			labels[i]:Destroy()
		end
	end
end

function Hud:_reloadLog()
	for _, child in ipairs(self.LogList:GetChildren()) do
		if child:IsA("TextLabel") then
			child:Destroy()
		end
	end
	for _, entry in ipairs(self.App.Mirror.History) do
		self:AddLog(entry)
	end
end

-- ------------------------------------------------------------ toast
function Hud:_buildToast()
	self.ToastFrame = self:Scaled(Theme.Panel({
		Name = "Toast",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 120),
		Size = UDim2.fromOffset(300, 34),
		AutomaticSize = Enum.AutomaticSize.X,
		Visible = false,
		Parent = self.Gui,
	}))
	New("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), Parent = self.ToastFrame })
	self.ToastLabel = Theme.Label({
		Text = "",
		Font = Theme.FontBold,
		TextSize = 14,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 1, 0),
		Parent = self.ToastFrame,
	})
	self._toastId = 0
end

function Hud:Toast(text, kind, seconds)
	self._toastId += 1
	local id = self._toastId
	self.ToastLabel.Text = text
	self.ToastLabel.TextColor3 = Theme.KindColor[kind] or C.Text
	self.ToastFrame.Visible = true
	self.ToastFrame.BackgroundTransparency = 0.12
	task.delay(seconds or 2.5, function()
		if self._toastId == id then
			self.ToastFrame.Visible = false
		end
	end)
end

-- ------------------------------------------------------------ seleção
function Hud:SelectBuilding(id)
	Inspector:Show(id)
	self:Relayout()
end

-- ------------------------------------------------------------ layout responsivo
function Hud:Relayout()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local vp = camera.ViewportSize
	if vp.X < 10 or vp.Y < 10 then
		return
	end
	local ui = Config.Client.Ui
	local s = math.clamp(math.min(vp.X, vp.Y) / ui.BaseShortSide, ui.MinScale, ui.MaxScale)
	self.Scale = s
	for _, scale in ipairs(self.Scales) do
		scale.Scale = s
	end
	local W, H = vp.X / s, vp.Y / s
	local portrait = vp.Y > vp.X
	self.Portrait = portrait
	local margin = 8

	-- Indicadores: quantas colunas cabem
	local n = #self.Chips
	local cols = math.clamp(math.floor((W - 2 * margin - 12 + GAP) / (CHIP_W + GAP)), 1, n)
	local rows = math.ceil(n / cols)
	local topW = cols * (CHIP_W + GAP) - GAP + 12
	local topH = rows * (CHIP_H + GAP) - GAP + 12 + 22
	self.Top.Size = UDim2.fromOffset(topW, topH)
	local topBottom = margin + topH * s

	-- Histórico
	local logW = portrait and math.min(W - 2 * margin, 420) or 270
	local logH = self.LogCollapsed and 26 or (portrait and 112 or 160)
	if portrait then
		self.Log.AnchorPoint = Vector2.new(0, 0)
		self.Log.Position = UDim2.fromOffset(margin, topBottom + 6)
	else
		self.Log.AnchorPoint = Vector2.new(1, 0)
		local logTop = (topW * s + margin * 2 + logW * s <= vp.X) and margin or (topBottom + 6)
		self.Log.Position = UDim2.new(1, -margin, 0, logTop)
	end
	self.Log.Size = UDim2.fromOffset(logW, logH)
	local logBottom = (portrait and (topBottom + 6) or self.Log.Position.Y.Offset) + logH * s

	self.ToastFrame.Position = UDim2.new(0.5, 0, 0, (portrait and logBottom or topBottom) + 8)

	-- Barra de construção e painéis inferiores
	local bottomY = BuildBar:Layout(W, H, s, margin)
	Inspector:Layout(W, H, s, margin, bottomY, portrait)
	DevPanel:Layout(W, H, s, margin, portrait and logBottom or topBottom)
end

function Hud:SetRole(isMayor, isDeveloper)
	BuildBar:SetRole(isMayor)
	DevPanel:SetEnabled(isDeveloper)
	self.ChipByName.Speed.Frame.AutoButtonColor = isMayor
	self:Relayout()
end

function Hud:Start()
	local mirror = self.App.Mirror
	mirror:On("Stats", function(stats)
		self:UpdateStats(stats)
		Inspector:Refresh()
	end)
	mirror:On("Log", function(entry)
		self:AddLog(entry)
	end)
	mirror:On("Toast", function(toast)
		self:Toast(toast.Text, toast.Kind)
	end)
	mirror:On("Reset", function()
		self:_reloadLog()
		Inspector:Show(nil)
	end)
	mirror:On("Changed", function()
		Inspector:Refresh()
	end)

	BuildBar:Start()
	Inspector:Start()
	DevPanel:Start()

	local function watchCamera()
		local camera = workspace.CurrentCamera
		if camera then
			camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
				self:Relayout()
			end)
		end
		self:Relayout()
	end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
	watchCamera()

	task.spawn(function()
		while true do
			self:_updateClock()
			task.wait(0.5)
		end
	end)
	if mirror.Stats then
		self:UpdateStats(mirror.Stats)
	end
end

return Hud
