-- RemoteService: recebe pedidos dos clientes, valida tipos/permissões/frequência e
-- encaminha aos serviços. O cliente nunca altera a cidade diretamente.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))

local RemoteService = {
	Name = "RemoteService",
	Implemented = true,
}

local GRID = Config.Game.GridSize

function RemoteService:Init(registry)
	self.R = registry
	self.Buckets = {} -- player -> { Tokens, Last }
	self.ToastRemote = Net.Event("Toast")
end

local function isInt(v, min, max)
	return type(v) == "number" and v == v and v % 1 == 0 and v >= min and v <= max
end

function RemoteService:_allow(player)
	local now = os.clock()
	local b = self.Buckets[player]
	if not b then
		b = { Tokens = Config.Game.RequestBurst, Last = now }
		self.Buckets[player] = b
	end
	b.Tokens = math.min(Config.Game.RequestBurst, b.Tokens + (now - b.Last) * Config.Game.RequestsPerSecond)
	b.Last = now
	if b.Tokens < 1 then
		return false
	end
	b.Tokens -= 1
	return true
end

function RemoteService:Start()
	Players.PlayerRemoving:Connect(function(player)
		self.Buckets[player] = nil
	end)

	Net.Function("CityRequest").OnServerInvoke = function(player, action, payload)
		local ok, success, message = pcall(self.HandleCity, self, player, action, payload)
		if not ok then
			warn("[RemoteService] erro em " .. tostring(action) .. ": " .. tostring(success))
			return { Ok = false, Message = "Erro no servidor" }
		end
		return { Ok = success == true, Message = message }
	end

	Net.Function("GetSnapshot").OnServerInvoke = function(player)
		if not self:_allow(player) then
			return nil
		end
		return self:BuildSnapshot()
	end

	Net.Function("DevRequest").OnServerInvoke = function(player, action, payload)
		local ok, result = pcall(self.HandleDev, self, player, action, payload)
		if not ok then
			warn("[RemoteService] erro no painel dev: " .. tostring(result))
			return { Ok = false, Message = "Erro no servidor" }
		end
		return result
	end
end

function RemoteService:HandleCity(player, action, payload)
	if not self:_allow(player) then
		return false, "Muitas ações seguidas, aguarde"
	end
	if type(action) ~= "string" or type(payload) ~= "table" then
		return false, "Pedido inválido"
	end
	local R = self.R
	if not R.MayorService:CanBuild(player) then
		return false, "Apenas o prefeito pode administrar a cidade"
	end
	if R.PersistenceService.Loading then
		return false, "Carregando a cidade..."
	end

	if action == "place" then
		if type(payload.Type) ~= "string" or not isInt(payload.CX, 0, GRID - 1) or not isInt(payload.CZ, 0, GRID - 1) or not isInt(payload.Rot, 0, 3) then
			return false, "Dados de construção inválidos"
		end
		local ok, message = R.BuildingService:Place(payload.Type, payload.CX, payload.CZ, payload.Rot)
		return ok, message
	elseif action == "road" then
		for _, k in ipairs({ "AX", "AZ", "BX", "BZ" }) do
			if not isInt(payload[k], 0, GRID - 1) then
				return false, "Dados de estrada inválidos"
			end
		end
		return R.RoadService:PlaceLine(payload.AX, payload.AZ, payload.BX, payload.BZ)
	elseif action == "demolish" then
		if not isInt(payload.CX, 0, GRID - 1) or not isInt(payload.CZ, 0, GRID - 1) then
			return false, "Posição inválida"
		end
		local index = payload.CZ * GRID + payload.CX
		local occupant = R.GridService:GetOccupant(index)
		if occupant == nil then
			return false, "Nada para demolir aqui"
		elseif occupant == R.GridService.ROAD then
			return R.RoadService:Remove(index, true)
		end
		return R.BuildingService:Demolish(occupant)
	elseif action == "upgrade" then
		if type(payload.Id) ~= "string" or #payload.Id > 16 then
			return false, "Construção inválida"
		end
		return R.BuildingService:Upgrade(payload.Id)
	elseif action == "speed" then
		if not isInt(payload.Index, 1, #Config.Game.SpeedOptions) then
			return false, "Velocidade inválida"
		end
		return R.SimulationService:SetSpeed(payload.Index)
	end
	return false, "Ação desconhecida"
end

function RemoteService:HandleDev(player, action, payload)
	local R = self.R
	if not R.MayorService:IsDeveloper(player) then
		return { Ok = false, Message = "Acesso restrito ao desenvolvedor" }
	end
	if action == "live" then
		local ok, code, message = R.LiveIntegrationService:Submit(payload, { Source = "dev_panel", Player = player })
		return { Ok = ok, Code = code, Message = message, Status = R.LiveIntegrationService:GetStatus() }
	elseif action == "status" then
		return { Ok = true, Status = R.LiveIntegrationService:GetStatus() }
	end
	return { Ok = false, Message = "Ação desconhecida" }
end

function RemoteService:BuildSnapshot()
	local R = self.R
	return {
		Buildings = R.BuildingService:GetSerializedList(),
		Roads = R.RoadService:GetAllIndexes(),
		Protected = R.RoadService:GetProtectedIndexes(),
		History = R.EventService:GetHistory(),
		Stats = R.SimulationService:BuildStats(),
	}
end

function RemoteService:Toast(player, text, kind)
	self.ToastRemote:FireClient(player, { Text = text, Kind = kind or "info" })
end

return RemoteService
