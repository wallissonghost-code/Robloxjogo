-- RoadService: estradas, estrada de acesso protegida e conectividade da malha viária.
-- A conectividade é recalculada sob demanda (agrupada no fim do frame), nunca por frame.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local GridMath = require(Shared:WaitForChild("Sim"):WaitForChild("GridMath"))

local RoadService = {
	Name = "RoadService",
	Implemented = true,
}

local GRID = Config.Game.GridSize
local ROAD_DEF = Config.Buildings.Types.Road
local ROAD_COLOR = Color3.fromRGB(ROAD_DEF.Color[1], ROAD_DEF.Color[2], ROAD_DEF.Color[3])
local HIGHWAY_COLOR = Color3.fromRGB(58, 60, 66)

function RoadService:Init(registry)
	self.R = registry
	self.Roads = {} -- índice -> true
	self.Protected = {} -- estrada de acesso (não pode ser demolida nem custa manutenção)
	self.Parts = {}
	self.Connected = {}
	self.Sources = {}
	self.UserCount = 0
	self.DeltaRemote = Net.Event("CityDelta")
	self._dirty = false
end

function RoadService:Start()
	self:CreateEntranceRoad()
end

function RoadService:CreateEntranceRoad()
	local e = Config.Game.EntranceRoad
	local list = {}
	for z = e.FromZ, e.ToZ do
		table.insert(list, GridMath.Index(GRID, e.X, z))
	end
	self.Sources = { GridMath.Index(GRID, e.X, e.ToZ) } -- a borda do mapa é a "saída" da cidade
	self:_place(list, true, true)
	self:RecomputeNow()
end

function RoadService:_makePart(index, protected)
	local x, z = GridMath.Coords(GRID, index)
	local wx, wz = GridMath.CellCenter(Config.Game, x, z)
	local p = Instance.new("Part")
	p.Name = "Road"
	p.Anchored = true
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.Color = protected and HIGHWAY_COLOR or ROAD_COLOR
	p.Size = Vector3.new(Config.Game.CellSize, 0.2, Config.Game.CellSize)
	p.CFrame = CFrame.new(wx, Config.Game.GroundTop + 0.1, wz)
	p:SetAttribute("Cell", index)
	p.Parent = self.R.MapService.RoadsFolder
	return p
end

-- Coloca estradas (sem cobrança). Retorna a lista de células realmente adicionadas.
function RoadService:_place(indexes, protected, silent)
	local grid = self.R.GridService
	local added = {}
	for _, index in ipairs(indexes) do
		if not self.Roads[index] and not grid:IsOccupied(index) then
			self.Roads[index] = true
			if protected then
				self.Protected[index] = true
			else
				self.UserCount += 1
			end
			grid:Occupy({ index }, grid.ROAD)
			self.Parts[index] = self:_makePart(index, protected)
			table.insert(added, index)
		end
	end
	if #added > 0 and not silent then
		self.DeltaRemote:FireAllClients({ Op = "roads_add", Cells = added })
	end
	return added
end

-- Pedido do prefeito: traça estrada em "L" de A até B.
function RoadService:PlaceLine(ax, az, bx, bz)
	local grid = self.R.GridService
	if not (GridMath.InBounds(GRID, ax, az) and GridMath.InBounds(GRID, bx, bz)) then
		return false, "Fora do mapa"
	end
	local path = GridMath.RoadPath(ax, az, bx, bz, Config.Game.MaxRoadSegment)
	local newCells = {}
	for _, c in ipairs(path) do
		local index = GridMath.Index(GRID, c[1], c[2])
		local occupant = grid:GetOccupant(index)
		if occupant ~= nil and occupant ~= grid.ROAD then
			return false, "Caminho bloqueado por construção"
		end
		if occupant == nil then
			table.insert(newCells, index)
		end
	end
	if #newCells == 0 then
		return false, "Já existe estrada aqui"
	end
	local cost = #newCells * ROAD_DEF.Cost
	if not self.R.EconomyService:TrySpend(cost) then
		return false, "Saldo insuficiente (" .. tostring(cost) .. ")"
	end
	self:_place(newCells, false, false)
	self:MarkDirty()
	return true, string.format("%d trecho(s) de estrada", #newCells)
end

function RoadService:Remove(index, refund)
	if not self.Roads[index] then
		return false, "Não há estrada aqui"
	end
	if self.Protected[index] then
		return false, "A estrada de acesso não pode ser removida"
	end
	self.Roads[index] = nil
	self.UserCount -= 1
	self.R.GridService:Release({ index }, self.R.GridService.ROAD)
	local p = self.Parts[index]
	if p then
		p:Destroy()
		self.Parts[index] = nil
	end
	if refund then
		self.R.EconomyService:Add(math.floor(ROAD_DEF.Cost * Config.Game.DemolishRefund))
	end
	self.DeltaRemote:FireAllClients({ Op = "roads_remove", Cells = { index } })
	self:MarkDirty()
	return true, "Estrada removida"
end

-- Restaura estradas salvas (sem custo, sem broadcast individual).
function RoadService:Restore(indexes)
	local valid = {}
	for _, index in ipairs(indexes) do
		if type(index) == "number" and index >= 0 and index < GRID * GRID and index % 1 == 0 then
			table.insert(valid, index)
		end
	end
	self:_place(valid, false, true)
	self:MarkDirty()
end

-- Remove todas as estradas do jogador (mantém a estrada de acesso).
function RoadService:ClearUserRoads()
	for index in pairs(self.Roads) do
		if not self.Protected[index] then
			self.Roads[index] = nil
			self.R.GridService:Release({ index }, self.R.GridService.ROAD)
			local p = self.Parts[index]
			if p then
				p:Destroy()
				self.Parts[index] = nil
			end
		end
	end
	self.UserCount = 0
	self:RecomputeNow()
end

function RoadService:MarkDirty()
	if self._dirty then
		return
	end
	self._dirty = true
	task.defer(function()
		self._dirty = false
		self:RecomputeNow()
	end)
end

function RoadService:RecomputeNow()
	self.Connected = GridMath.ComputeRoadNetwork(GRID, self.Roads, self.Sources)
	local buildings = self.R.BuildingService
	if buildings and buildings.RefreshConnectivity then
		buildings:RefreshConnectivity()
	end
end

function RoadService:IsRoad(index)
	return self.Roads[index] == true
end

function RoadService:GetUserRoadCount()
	return self.UserCount
end

function RoadService:GetAllIndexes()
	local list = {}
	for index in pairs(self.Roads) do
		table.insert(list, index)
	end
	return list
end

function RoadService:GetUserIndexes()
	local list = {}
	for index in pairs(self.Roads) do
		if not self.Protected[index] then
			table.insert(list, index)
		end
	end
	return list
end

function RoadService:GetProtectedIndexes()
	local list = {}
	for index in pairs(self.Protected) do
		table.insert(list, index)
	end
	return list
end

return RoadService
