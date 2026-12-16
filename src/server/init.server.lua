-- Prefeito vs. Chat: Cidade do Caos — servidor (autoridade da simulação).
-- Inicializa os serviços em ordem fixa: Init (referências) e depois Start (efeitos).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))

Net.Setup()

local Services = script:WaitForChild("Services")

local ORDER = {
	"EventService",
	"MapService",
	"GridService",
	"RoadService",
	"BuildingService",
	"EconomyService",
	"UtilityService",
	"PopulationService",
	"CitizenService",
	"MemoryService",
	"DisasterService",
	"EmergencyService",
	"SimulationService",
	"PersistenceService", -- antes do MayorService: o carregamento acontece ao definir o prefeito
	"LiveIntegrationService",
	"RemoteService",
	"MayorService", -- por último: só atribui o prefeito com tudo pronto
}

local registry = {}
for _, name in ipairs(ORDER) do
	registry[name] = require(Services:WaitForChild(name))
end

for _, name in ipairs(ORDER) do
	local service = registry[name]
	if service.Init then
		service:Init(registry)
	end
end

for _, name in ipairs(ORDER) do
	local service = registry[name]
	if service.Start then
		local ok, err = pcall(service.Start, service)
		if not ok then
			warn(string.format("[Cidade] Falha ao iniciar %s: %s", name, tostring(err)))
		end
	end
end

print("[Cidade] Servidor pronto.")
