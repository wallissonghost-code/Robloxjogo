-- CityMirror: cópia local (somente leitura) do estado da cidade enviado pelo servidor.
-- Usada para pré-visualizar posicionamento, selecionar construções e desenhar a multidão.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local GridMath = require(Shared:WaitForChild("Sim"):WaitForChild("GridMath"))

local CityMirror = {
	ROAD = "road",
}

local GRID = Config.Game.GridSize

function CityMirror:Init(app)
	self.App = app
	self.Buildings = {}
	self.Cells = {}
	self.Roads = {}
	self.Protected = {}
	self.Stats = nil
	self.StatsReceivedAt = 0
	self.History = {}
	self.Ready = false
	self._roadList = nil
	self._listeners = { Changed = {}, Stats = {}, Log = {}, Toast = {}, Reset = {} }
end

function CityMirror:On(name, callback)
	table.insert(self._listeners[name], callback)
end

function CityMirror:_emit(name, ...)
	for _, callback in ipairs(self._listeners[name]) do
		task.spawn(callback, ...)
	end
end

function CityMirror:Start()
	local pending = {}
	local snapshotLoaded = false

	Net.Event("CityDelta").OnClientEvent:Connect(function(delta)
		if not snapshotLoaded and delta.Op ~= "reset" then
			table.insert(pending, delta)
			return
		end
		self:ApplyDelta(delta)
	end)
	Net.Event("Stats").OnClientEvent:Connect(function(stats)
		self:_setStats(stats)
	end)
	Net.Event("Log").OnClientEvent:Connect(function(entry)
		table.insert(self.History, entry)
		if #self.History > 40 then
			table.remove(self.History, 1)
		end
		self:_emit("Log", entry)
	end)
	Net.Event("Toast").OnClientEvent:Connect(function(toast)
		self:_emit("Toast", toast)
	end)

	task.spawn(function()
		local snapshot = nil
		for attempt = 1, 10 do
			local ok, result = pcall(function()
				return Net.Function("GetSnapshot"):InvokeServer()
			end)
			if ok and type(result) == "table" then
				snapshot = result
				break
			end
			task.wait(attempt)
		end
		if snapshot then
			self:_loadSnapshot(snapshot)
		end
		snapshotLoaded = true
		for _, delta in ipairs(pending) do
			self:ApplyDelta(delta)
		end
		table.clear(pending)
		self.Ready = true
	end)
end

function CityMirror:_setStats(stats)
	self.Stats = stats
	self.StatsReceivedAt = os.clock()
	self:_emit("Stats", stats)
end

function CityMirror:_loadSnapshot(snapshot)
	table.clear(self.Buildings)
	table.clear(self.Cells)
	table.clear(self.Roads)
	table.clear(self.Protected)
	for _, index in ipairs(snapshot.Roads or {}) do
		self.Roads[index] = true
		self.Cells[index] = self.ROAD
	end
	for _, index in ipairs(snapshot.Protected or {}) do
		self.Protected[index] = true
	end
	for _, b in ipairs(snapshot.Buildings or {}) do
		self:_addBuilding(b)
	end
	self.History = snapshot.History or {}
	self._roadList = nil
	if snapshot.Stats then
		self:_setStats(snapshot.Stats)
	end
	self:_emit("Reset")
	self:_emit("Changed")
end

function CityMirror:_addBuilding(b)
	local def = Config.Buildings.Types[b.Type]
	if not def then
		return
	end
	local old = self.Buildings[b.Id]
	if old then
		self:_removeBuilding(b.Id)
	end
	b.Cells = GridMath.FootprintCells(GRID, def.Size, b.CX, b.CZ, b.Rot) or {}
	self.Buildings[b.Id] = b
	for _, index in ipairs(b.Cells) do
		self.Cells[index] = b.Id
	end
end

function CityMirror:_removeBuilding(id)
	local b = self.Buildings[id]
	if not b then
		return
	end
	for _, index in ipairs(b.Cells) do
		if self.Cells[index] == id then
			self.Cells[index] = nil
		end
	end
	self.Buildings[id] = nil
end

function CityMirror:ApplyDelta(delta)
	local op = delta.Op
	if op == "reset" then
		self:_loadSnapshot(delta.Snapshot or {})
		return
	elseif op == "add" or op == "update" then
		self:_addBuilding(delta.Building)
	elseif op == "remove" then
		self:_removeBuilding(delta.Id)
	elseif op == "roads_add" then
		for _, index in ipairs(delta.Cells) do
			self.Roads[index] = true
			self.Cells[index] = self.ROAD
		end
		self._roadList = nil
	elseif op == "roads_remove" then
		for _, index in ipairs(delta.Cells) do
			self.Roads[index] = nil
			if self.Cells[index] == self.ROAD then
				self.Cells[index] = nil
			end
		end
		self._roadList = nil
	end
	self:_emit("Changed", delta)
end

function CityMirror:GetOccupant(index)
	return self.Cells[index]
end

function CityMirror:GetBuilding(id)
	return self.Buildings[id]
end

function CityMirror:IsRoad(index)
	return self.Roads[index] == true
end

function CityMirror:CanPlace(typeId, cx, cz, rot)
	local def = Config.Buildings.Types[typeId]
	if not def then
		return false, "Tipo inválido", nil
	end
	return GridMath.CanPlace(GRID, def.Size, cx, cz, rot, function(index)
		return self.Cells[index] ~= nil
	end)
end

-- Lista de estradas (cacheada) para a multidão visual.
function CityMirror:GetRoadList()
	if not self._roadList then
		local list = {}
		for index in pairs(self.Roads) do
			table.insert(list, index)
		end
		self._roadList = list
	end
	return self._roadList
end

-- Minutos de jogo interpolados entre as atualizações do servidor.
function CityMirror:GetClockMinutes()
	local s = self.Stats
	if not s then
		return Config.Game.StartDate.Hour * 60
	end
	local elapsed = (os.clock() - self.StatsReceivedAt) * (s.MinutesPerSecond or 0)
	return s.Minutes + math.min(elapsed, 59)
end

function CityMirror:GetBalance()
	return self.Stats and self.Stats.Balance or 0
end

return CityMirror
