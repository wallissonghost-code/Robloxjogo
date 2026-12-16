-- PersistenceService: salva e carrega a cidade do prefeito no DataStore.
-- Se o DataStore estiver indisponível (ex.: Studio sem acesso às APIs), o jogo segue sem salvar.
-- Se a leitura falhar, o salvamento fica bloqueado na sessão para não sobrescrever a cidade salva.

local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local PersistenceService = {
	Name = "PersistenceService",
	Implemented = true,
}

local P = Config.Game.Persistence

function PersistenceService:Init(registry)
	self.R = registry
	self.Store = nil
	self.Available = false
	self.SaveBlocked = {} -- userId -> true quando a leitura falhou
	self.Loading = false
end

function PersistenceService:Start()
	if not P.Enabled then
		return
	end
	local ok, store = pcall(function()
		return DataStoreService:GetDataStore(P.DataStoreName)
	end)
	if ok and store then
		self.Store = store
		self.Available = true
	else
		warn("[Persistence] DataStore indisponível: " .. tostring(store))
	end

	task.spawn(function()
		while true do
			task.wait(P.AutosaveSeconds)
			local mayor = self.R.MayorService:GetMayor()
			if mayor then
				self:SaveFor(mayor)
			end
		end
	end)

	game:BindToClose(function()
		local mayor = self.R.MayorService:GetMayor()
		if mayor then
			self:SaveFor(mayor)
		end
	end)
end

local function keyFor(player)
	return "city_" .. tostring(player.UserId)
end

function PersistenceService:Serialize()
	local R = self.R
	local buildings = {}
	for _, b in ipairs(R.BuildingService:List()) do
		table.insert(buildings, {
			Id = b.Id,
			Type = b.Type,
			CX = b.CX,
			CZ = b.CZ,
			Rot = b.Rot,
			Level = b.Level,
			Integrity = math.floor(b.Integrity * 10 + 0.5) / 10,
		})
	end
	return {
		Version = P.SchemaVersion,
		SavedAt = os.time(),
		Balance = R.EconomyService.Balance,
		Population = R.PopulationService.Population,
		Approval = R.PopulationService.Approval,
		GoalReached = R.PopulationService.GoalReached,
		GameMinutes = R.SimulationService.GameMinutes,
		NextId = R.BuildingService.NextId,
		Roads = R.RoadService:GetUserIndexes(),
		Buildings = buildings,
	}
end

function PersistenceService:SaveFor(player)
	if not self.Available or self.Loading or self.SaveBlocked[player.UserId] then
		return false
	end
	local data = self:Serialize()
	for attempt = 1, 3 do
		local ok, err = pcall(function()
			self.Store:SetAsync(keyFor(player), data, { player.UserId })
		end)
		if ok then
			return true
		end
		warn(string.format("[Persistence] falha ao salvar (tentativa %d): %s", attempt, tostring(err)))
		task.wait(attempt * 2)
	end
	return false
end

function PersistenceService:LoadFor(player)
	if not self.Available then
		self.R.EventService:Log("Salvamento indisponível neste servidor.", "info")
		return false
	end
	self.Loading = true
	local data, lastErr
	local loaded = false
	for attempt = 1, 3 do
		local ok, result = pcall(function()
			return self.Store:GetAsync(keyFor(player))
		end)
		if ok then
			data = result
			loaded = true
			break
		end
		lastErr = result
		-- No Studio sem acesso às APIs o erro é permanente: não adianta repetir.
		if string.find(tostring(result), "Studio", 1, true) then
			break
		end
		task.wait(attempt)
	end
	self.Loading = false

	if not loaded then
		self.SaveBlocked[player.UserId] = true
		warn("[Persistence] falha ao carregar: " .. tostring(lastErr))
		self.R.EventService:Log("Não foi possível carregar a cidade salva. Salvamento desativado nesta sessão.", "bad")
		return false
	end
	if self.R.MayorService:GetMayor() ~= player then
		return false -- o jogador saiu durante o carregamento
	end
	if type(data) ~= "table" or data.Version ~= P.SchemaVersion then
		self.R.EventService:Log("Nova cidade iniciada.", "info")
		return true
	end
	self:Apply(data)
	return true
end

function PersistenceService:Apply(data)
	local R = self.R
	R.SimulationService:NewCity()

	if type(data.Roads) == "table" then
		R.RoadService:Restore(data.Roads)
	end
	local restored, skipped = 0, 0
	if type(data.Buildings) == "table" then
		for _, s in ipairs(data.Buildings) do
			if type(s) == "table" and Config.Buildings.Types[s.Type] then
				if s.Type == "CityHall" then
					for _, b in pairs(R.BuildingService.Buildings) do
						if b.Type == "CityHall" and type(s.Integrity) == "number" then
							b.Integrity = math.clamp(s.Integrity, 0, 100)
						end
					end
				else
					local ok = R.BuildingService:Place(s.Type, s.CX, s.CZ, s.Rot, {
						Free = true,
						Silent = true,
						Id = type(s.Id) == "string" and s.Id or nil,
						Level = s.Level,
						Integrity = s.Integrity,
					})
					if ok then
						restored += 1
					else
						skipped += 1
					end
				end
			end
		end
	end

	if type(data.NextId) == "number" then
		R.BuildingService.NextId = math.max(R.BuildingService.NextId, data.NextId)
	end
	if type(data.Balance) == "number" then
		R.EconomyService.Balance = data.Balance
	end
	if type(data.Population) == "number" then
		R.PopulationService.Population = math.max(0, math.floor(data.Population))
	end
	if type(data.Approval) == "number" then
		R.PopulationService.Approval = math.clamp(data.Approval, 0, 100)
	end
	R.PopulationService.GoalReached = data.GoalReached == true
	if type(data.GameMinutes) == "number" then
		R.SimulationService.GameMinutes = math.max(0, math.floor(data.GameMinutes / 60) * 60)
	end

	R.RoadService:RecomputeNow()
	R.SimulationService:BroadcastReset()
	R.EventService:Log(string.format("Cidade carregada: %d construções restauradas.", restored), "good")
	if skipped > 0 then
		R.EventService:Log(string.format("%d construções não puderam ser restauradas.", skipped), "bad")
	end
end

return PersistenceService
