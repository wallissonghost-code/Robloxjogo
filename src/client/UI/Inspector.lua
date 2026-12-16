-- Inspector: detalhes da construção selecionada (nível, integridade, estado, capacidade,
-- consumo, manutenção) com ações de melhorar e demolir.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local Format = require(Shared:WaitForChild("Format"))
local CityRules = require(Shared:WaitForChild("Sim"):WaitForChild("CityRules"))

local Theme = require(script.Parent:WaitForChild("Theme"))

local Inspector = {}

local C = Theme.Colors
local New = Theme.New
local DEFS = Config.Buildings.Types
local LEVELS = Config.Buildings.Levels
local W, H = 250, 196

function Inspector:Init(app, hud)
	self.App = app
	self.Hud = hud
	self.SelectedId = nil

	self.Frame = hud:Scaled(Theme.Panel({
		Name = "Inspector",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 8, 1, -90),
		Size = UDim2.fromOffset(W, H),
		Visible = false,
		Parent = hud.Gui,
	}))
	self.Title = Theme.Label({
		Text = "",
		Font = Theme.FontBold,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(10, 6),
		Size = UDim2.new(1, -44, 0, 20),
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = self.Frame,
	})
	local close = Theme.Button({ Text = "✕", TextSize = 14, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 6), Size = UDim2.fromOffset(26, 22), Parent = self.Frame })
	close.Activated:Connect(function()
		hud:SelectBuilding(nil)
	end)
	self.Body = Theme.Label({
		Text = "",
		RichText = true,
		TextSize = 12,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		LineHeight = 1.1,
		Position = UDim2.fromOffset(10, 30),
		Size = UDim2.new(1, -20, 1, -72),
		Parent = self.Frame,
	})
	self.IntegrityBar = New("Frame", {
		BackgroundColor3 = C.PanelAlt,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 10, 1, -42),
		Size = UDim2.new(1, -20, 0, 5),
		Parent = self.Frame,
	}, { Theme.Corner(3) })
	self.IntegrityFill = New("Frame", { BackgroundColor3 = C.Good, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), Parent = self.IntegrityBar }, { Theme.Corner(3) })

	self.UpgradeBtn = Theme.Button({
		Text = "Melhorar",
		TextSize = 12,
		BackgroundColor3 = Color3.fromRGB(45, 110, 190),
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 10, 1, -8),
		Size = UDim2.new(0.5, -14, 0, 28),
		Parent = self.Frame,
	})
	self.DemolishBtn = Theme.Button({
		Text = "🧨 Demolir",
		TextSize = 12,
		BackgroundColor3 = Color3.fromRGB(150, 50, 50),
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -10, 1, -8),
		Size = UDim2.new(0.5, -14, 0, 28),
		Parent = self.Frame,
	})
	self.UpgradeBtn.Activated:Connect(function()
		self:_request("upgrade")
	end)
	self.DemolishBtn.Activated:Connect(function()
		self:_request("demolish")
	end)

	self.Highlight = New("SelectionBox", {
		Name = "SelectedBuilding",
		Color3 = C.Accent,
		LineThickness = 0.3,
		SurfaceTransparency = 1,
	})
end

function Inspector:Start() end

function Inspector:_request(action)
	local b = self.SelectedId and self.App.Mirror:GetBuilding(self.SelectedId)
	if not b then
		return
	end
	local payload = action == "upgrade" and { Id = b.Id } or { CX = b.CX, CZ = b.CZ }
	task.spawn(function()
		local ok, result = pcall(function()
			return Net.Function("CityRequest"):InvokeServer(action, payload)
		end)
		if ok and type(result) == "table" then
			self.Hud:Toast(result.Message or "", result.Ok and "good" or "bad")
			if result.Ok and action == "demolish" then
				self.Hud:SelectBuilding(nil)
			end
		else
			self.Hud:Toast("Sem resposta do servidor", "bad")
		end
	end)
end

function Inspector:Show(id)
	self.SelectedId = id
	self:Refresh()
end

local function yesNo(v)
	return v and "<font color=\"#6EDC8C\">sim</font>" or "<font color=\"#FF6E64\">não</font>"
end

function Inspector:Refresh()
	local b = self.SelectedId and self.App.Mirror:GetBuilding(self.SelectedId)
	if not b then
		self.Frame.Visible = false
		self.Highlight.Adornee = nil
		self.Highlight.Parent = nil
		self.SelectedId = nil
		return
	end
	local def = DEFS[b.Type]
	local cap = CityRules.LevelMult(LEVELS, "Capacity", b.Level)
	local cons = CityRules.LevelMult(LEVELS, "Consumption", b.Level)
	local maint = def.Maintenance * CityRules.LevelMult(LEVELS, "Maintenance", b.Level)

	self.Title.Text = string.format("%s %s  <%s>", def.Icon, def.Name, b.Id)
	local lines = {
		string.format("Nível <b>%d/%d</b> · Integridade <b>%d%%</b>", b.Level, def.Upgradable and Config.Game.MaxLevel or 1, b.Integrity),
		string.format("Estrada %s · Energia %s · Água %s", yesNo(b.Connected), yesNo(b.Powered), yesNo(b.Watered)),
	}
	local capacity = {}
	if def.Residents then
		table.insert(capacity, string.format("%d moradores", math.floor(def.Residents * cap)))
	end
	if def.Jobs and def.Jobs > 0 then
		table.insert(capacity, string.format("%d empregos", math.floor(def.Jobs * cap)))
	end
	if def.PowerProduction then
		table.insert(capacity, string.format("gera %d energia", math.floor(def.PowerProduction * cap)))
	end
	if def.WaterProduction then
		table.insert(capacity, string.format("gera %d água", math.floor(def.WaterProduction * cap)))
	end
	if #capacity > 0 then
		table.insert(lines, "Capacidade: " .. table.concat(capacity, ", "))
	end
	local use = {}
	if def.PowerUse then
		table.insert(use, string.format("⚡%s", tostring(math.floor(def.PowerUse * cons * 10 + 0.5) / 10)))
	end
	if def.WaterUse then
		table.insert(use, string.format("💧%s", tostring(math.floor(def.WaterUse * cons * 10 + 0.5) / 10)))
	end
	table.insert(lines, string.format("Consumo: %s · Manutenção %s/dia", #use > 0 and table.concat(use, " ") or "—", Format.Money(maint)))
	if not b.Functional then
		table.insert(lines, "<font color=\"#FF6E64\">Fora de funcionamento</font>")
	end
	self.Body.Text = table.concat(lines, "\n")

	self.IntegrityFill.Size = UDim2.fromScale(math.clamp(b.Integrity / 100, 0, 1), 1)
	self.IntegrityFill.BackgroundColor3 = b.Integrity >= 70 and C.Good or b.Integrity >= 40 and C.Warn or C.Bad

	local isMayor = self.App.IsMayor
	local upgradeCost = CityRules.UpgradeCost(def, b.Level, Config.Buildings, Config.Game.MaxLevel)
	self.UpgradeBtn.Visible = isMayor and upgradeCost ~= nil
	if upgradeCost then
		self.UpgradeBtn.Text = "⬆ Nível " .. (b.Level + 1) .. " · " .. Format.Money(upgradeCost)
		self.UpgradeBtn.BackgroundColor3 = self.App.Mirror:GetBalance() >= upgradeCost and Color3.fromRGB(45, 110, 190) or Color3.fromRGB(80, 80, 90)
	end
	self.DemolishBtn.Visible = isMayor and def.Demolishable == true
	self.Frame.Visible = true

	local folder = workspace:FindFirstChild("City")
	local model = folder and folder:FindFirstChild("Buildings") and folder.Buildings:FindFirstChild(b.Id)
	self.Highlight.Adornee = model
	self.Highlight.Parent = model and workspace:FindFirstChild("ClientPreview") or nil
end

function Inspector:Layout(Wv, _H, s, margin, bottomUsed, portrait)
	local width = portrait and math.min(Wv - 2 * margin, 380) or W
	self.Frame.Size = UDim2.fromOffset(width, H)
	self.Frame.Position = UDim2.new(0, margin, 1, -(bottomUsed + 6))
end

return Inspector
