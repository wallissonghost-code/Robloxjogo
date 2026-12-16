-- UtilityService: produção e distribuição de energia e água, com modificadores temporários
-- (usados pelos eventos externos de ajuda/sabotagem).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local CityRules = require(Shared:WaitForChild("Sim"):WaitForChild("CityRules"))

local UtilityService = {
	Name = "UtilityService",
	Implemented = true,
}

function UtilityService:Init(registry)
	self.R = registry
	self:Reset()
end

function UtilityService:Reset()
	self.Modifiers = {} -- { Resource, Multiplier, ExpiresAt (minutos de jogo), Label }
	self.Totals = { PowerSupply = 0, PowerDemand = 0, WaterSupply = 0, WaterDemand = 0, PowerUsed = 0, WaterUsed = 0 }
	self.Statuses = {}
end

-- resource: "power" | "water"; durationHours em horas de jogo.
function UtilityService:AddModifier(resource, multiplier, durationHours, label)
	if resource ~= "power" and resource ~= "water" then
		return false
	end
	local now = self.R.SimulationService:GetGameMinutes()
	table.insert(self.Modifiers, {
		Resource = resource,
		Multiplier = multiplier,
		ExpiresAt = now + durationHours * 60,
		Label = label or "Modificador",
	})
	self.R.SimulationService:RequestRefresh()
	return true
end

-- Remove modificadores vencidos e retorna os multiplicadores combinados.
function UtilityService:GetMultipliers()
	local now = self.R.SimulationService:GetGameMinutes()
	local mults = { power = 1, water = 1 }
	local clamp = Config.LiveEvents.UtilityMultiplierClamp
	for i = #self.Modifiers, 1, -1 do
		local m = self.Modifiers[i]
		if now >= m.ExpiresAt then
			table.remove(self.Modifiers, i)
			self.R.EventService:Log("Fim do efeito: " .. m.Label, "info")
		else
			mults[m.Resource] *= m.Multiplier
		end
	end
	mults.power = math.clamp(mults.power, clamp[1], clamp[2])
	mults.water = math.clamp(mults.water, clamp[1], clamp[2])
	return mults
end

function UtilityService:GetActiveModifiers()
	local now = self.R.SimulationService:GetGameMinutes()
	local list = {}
	for _, m in ipairs(self.Modifiers) do
		table.insert(list, {
			Label = m.Label,
			Resource = m.Resource,
			Multiplier = m.Multiplier,
			HoursLeft = math.max(0, math.ceil((m.ExpiresAt - now) / 60)),
		})
	end
	return list
end

function UtilityService:Recompute()
	local totals, statuses = CityRules.AllocateUtilities(self.R.BuildingService:List(), Config.Buildings, self:GetMultipliers())
	self.Totals = totals
	self.Statuses = statuses
	self.R.BuildingService:ApplyStatuses(statuses)
	return totals, statuses
end

return UtilityService
