-- BuildingService: construções (posicionamento, demolição, melhoria, integridade e modelos).
-- Cada construção tem: Id único, Type, posição/rotação na grade, Level, Integrity,
-- e (via Config) custo, capacidade, consumo e manutenção.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local Format = require(Shared:WaitForChild("Format"))
local BuildingModels = require(Shared:WaitForChild("BuildingModels"))
local GridMath = require(Shared:WaitForChild("Sim"):WaitForChild("GridMath"))
local CityRules = require(Shared:WaitForChild("Sim"):WaitForChild("CityRules"))

local BuildingService = {
	Name = "BuildingService",
	Implemented = true,
}

local DEFS = Config.Buildings.Types
local GRID = Config.Game.GridSize

function BuildingService:Init(registry)
	self.R = registry
	self.Buildings = {} -- id -> registro
	self.NextId = 1
	self.DeltaRemote = Net.Event("CityDelta")
end

function BuildingService:Start()
	self:PlaceCityHall()
end

function BuildingService:PlaceCityHall()
	local h = Config.Game.CityHall
	local ok, reason = self:Place("CityHall", h.CX, h.CZ, h.Rot, { System = true, Free = true, Silent = true })
	if not ok then
		warn("[BuildingService] Não foi possível criar a prefeitura: " .. tostring(reason))
	end
end

function BuildingService:NewId()
	local id = string.format("B%06d", self.NextId)
	self.NextId += 1
	return id
end

-- Dados compactos enviados ao cliente.
function BuildingService:Serialize(b)
	return {
		Id = b.Id,
		Type = b.Type,
		CX = b.CX,
		CZ = b.CZ,
		Rot = b.Rot,
		Level = b.Level,
		Integrity = math.floor(b.Integrity + 0.5),
		Connected = b.Connected,
		Powered = b.Status.Powered,
		Watered = b.Status.Watered,
		Functional = b.Status.Functional,
	}
end

function BuildingService:GetSerializedList()
	local list = {}
	for _, b in pairs(self.Buildings) do
		table.insert(list, self:Serialize(b))
	end
	return list
end

-- Lista para as regras da simulação (ordenada por Id para resultados determinísticos).
function BuildingService:List()
	local list = {}
	for _, b in pairs(self.Buildings) do
		table.insert(list, b)
	end
	table.sort(list, function(a, c)
		return a.Id < c.Id
	end)
	return list
end

function BuildingService:CountType(typeId)
	local n = 0
	for _, b in pairs(self.Buildings) do
		if b.Type == typeId then
			n += 1
		end
	end
	return n
end

function BuildingService:Get(id)
	return self.Buildings[id]
end

function BuildingService:_seed(id)
	return tonumber(string.sub(id, 2)) or 0
end

function BuildingService:_buildModel(b)
	if b.Model then
		b.Model:Destroy()
	end
	local model = BuildingModels.Create(b.Type, b.Level, { Seed = self:_seed(b.Id) })
	model.Name = b.Id
	model:SetAttribute("BuildingId", b.Id)
	model:SetAttribute("BuildingType", b.Type)
	model:PivotTo(BuildingModels.PlacementCFrame(b.Type, b.CX, b.CZ, b.Rot))
	model.Parent = self.R.MapService.BuildingsFolder
	b.Model = model
	b.Alert = nil
	self:_updateAlert(b)
end

-- Ícone de alerta (sem estrada / energia / água), atualizado só quando o estado muda.
function BuildingService:_updateAlert(b)
	local icon = nil
	if not b.Connected then
		icon = "🛣️"
	elseif not b.Status.Powered then
		icon = "⚡"
	elseif not b.Status.Watered then
		icon = "💧"
	end
	if b.AlertIcon == icon and (icon == nil or b.Alert) then
		return
	end
	b.AlertIcon = icon
	if icon == nil then
		if b.Alert then
			b.Alert:Destroy()
			b.Alert = nil
		end
		return
	end
	if not b.Alert and b.Model and b.Model.PrimaryPart then
		local gui = Instance.new("BillboardGui")
		gui.Name = "Alert"
		gui.Size = UDim2.fromOffset(34, 34)
		gui.StudsOffset = Vector3.new(0, (b.Model:GetAttribute("Height") or 8) + 4, 0)
		gui.AlwaysOnTop = true
		gui.MaxDistance = 650
		gui.LightInfluence = 0
		local label = Instance.new("TextLabel")
		label.Name = "Icon"
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundColor3 = Color3.fromRGB(220, 60, 60)
		label.BackgroundTransparency = 0.1
		label.TextScaled = true
		label.Font = Enum.Font.GothamBold
		label.TextColor3 = Color3.new(1, 1, 1)
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = label
		label.Parent = gui
		gui.Parent = b.Model.PrimaryPart
		b.Alert = gui
	end
	if b.Alert then
		b.Alert.Icon.Text = icon
	end
end

function BuildingService:_broadcast(op, b)
	if op == "remove" then
		self.DeltaRemote:FireAllClients({ Op = "remove", Id = b.Id })
	else
		self.DeltaRemote:FireAllClients({ Op = op, Building = self:Serialize(b) })
	end
end

-- opts: Free (sem custo), System (ignora Buildable/Unique), Silent (sem broadcast),
--       Id, Level, Integrity (restauração de salvamento)
function BuildingService:Place(typeId, cx, cz, rot, opts)
	opts = opts or {}
	local def = DEFS[typeId]
	if not def or typeId == "Road" then
		return false, "Tipo inválido"
	end
	if not opts.System then
		if not def.Buildable then
			return false, "Não é possível construir: " .. def.Name
		end
		if def.Unique and self:CountType(typeId) > 0 then
			return false, "Já existe: " .. def.Name
		end
	end
	local ok, reason, cells = self.R.GridService:CanPlace(typeId, cx, cz, rot)
	if not ok then
		return false, reason
	end
	if not opts.Free then
		if not self.R.EconomyService:TrySpend(def.Cost) then
			return false, "Saldo insuficiente (" .. Format.Money(def.Cost) .. ")"
		end
	end

	local id = opts.Id or self:NewId()
	local level = math.clamp(math.floor(opts.Level or 1), 1, Config.Game.MaxLevel)
	local b = {
		Id = id,
		Type = typeId,
		CX = cx,
		CZ = cz,
		Rot = rot,
		Level = level,
		Integrity = math.clamp(opts.Integrity or def.MaxIntegrity, 0, def.MaxIntegrity),
		Cells = cells,
		Connected = GridMath.TouchesRoad(GRID, cells, self.R.RoadService.Connected),
		Status = { Powered = false, Watered = false, Functional = false },
	}
	self.R.GridService:Occupy(cells, id)
	self.Buildings[id] = b
	self:_buildModel(b)
	if not opts.Silent then
		self:_broadcast("add", b)
		self.R.SimulationService:RequestRefresh()
	end
	return true, "Nova construção: " .. def.Name, b
end

function BuildingService:Demolish(id)
	local b = self.Buildings[id]
	if not b then
		return false, "Construção não encontrada"
	end
	local def = DEFS[b.Type]
	if not def.Demolishable then
		return false, "Não é possível demolir: " .. def.Name
	end
	local refund = math.floor(def.Cost * Config.Game.DemolishRefund)
	self:_remove(b, false)
	self.R.EconomyService:Add(refund)
	self.R.SimulationService:RequestRefresh()
	return true, string.format("Demolição: %s (+%s)", def.Name, Format.Money(refund))
end

function BuildingService:_remove(b, silent)
	self.R.GridService:Release(b.Cells, b.Id)
	self.Buildings[b.Id] = nil
	if b.Model then
		b.Model:Destroy()
	end
	if not silent then
		self:_broadcast("remove", b)
	end
end

function BuildingService:Upgrade(id)
	local b = self.Buildings[id]
	if not b then
		return false, "Construção não encontrada"
	end
	local def = DEFS[b.Type]
	local cost = CityRules.UpgradeCost(def, b.Level, Config.Buildings, Config.Game.MaxLevel)
	if not cost then
		return false, "Nível máximo ou não melhorável"
	end
	if not b.Connected then
		return false, "Conecte à estrada antes de melhorar"
	end
	if not self.R.EconomyService:TrySpend(cost) then
		return false, "Saldo insuficiente (" .. Format.Money(cost) .. ")"
	end
	b.Level += 1
	self:_buildModel(b)
	self:_broadcast("update", b)
	self.R.SimulationService:RequestRefresh()
	return true, string.format("%s agora no nível %d", def.Name, b.Level)
end

-- Recalcula quais construções tocam a malha viária conectada.
function BuildingService:RefreshConnectivity()
	local connectedRoads = self.R.RoadService.Connected
	local changed = false
	for _, b in pairs(self.Buildings) do
		local now = GridMath.TouchesRoad(GRID, b.Cells, connectedRoads)
		if now ~= b.Connected then
			b.Connected = now
			changed = true
			self:_updateAlert(b)
			self:_broadcast("update", b)
		end
	end
	if changed and self.R.SimulationService.RequestRefresh then
		self.R.SimulationService:RequestRefresh()
	end
end

-- Aplica o resultado da distribuição de energia/água.
function BuildingService:ApplyStatuses(statuses)
	for id, b in pairs(self.Buildings) do
		local st = statuses[id]
		if st then
			local s = b.Status
			if s.Powered ~= st.Powered or s.Watered ~= st.Watered or s.Functional ~= st.Functional then
				b.Status = st
				self:_updateAlert(b)
				self:_broadcast("update", b)
			end
		end
	end
end

-- Integridade diária (cai com saldo negativo, recupera com manutenção em dia).
function BuildingService:DailyIntegrity(isBroke)
	for _, b in pairs(self.Buildings) do
		local def = DEFS[b.Type]
		local before = math.floor(b.Integrity + 0.5)
		b.Integrity = CityRules.IntegrityStep(b.Integrity, isBroke, Config.Buildings.Integrity, def.MaxIntegrity)
		if math.floor(b.Integrity + 0.5) ~= before then
			self:_broadcast("update", b)
		end
	end
end

-- Remove tudo (troca de prefeito / carregamento). Não devolve dinheiro.
function BuildingService:ClearAll()
	for _, b in pairs(self.Buildings) do
		self:_remove(b, true)
	end
	self.NextId = 1
end

return BuildingService
