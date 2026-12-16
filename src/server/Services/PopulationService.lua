-- PopulationService: população simulada (número agregado, sem NPC por habitante),
-- moradias, empregos e aprovação do prefeito.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Format = require(Shared:WaitForChild("Format"))
local CityRules = require(Shared:WaitForChild("Sim"):WaitForChild("CityRules"))

local PopulationService = {
	Name = "PopulationService",
	Implemented = true,
	Milestones = { 50, 100, 250, 500, 750 },
}

function PopulationService:Init(registry)
	self.R = registry
	self:Reset()
end

function PopulationService:Reset()
	self.Population = 0
	self.Approval = Config.Population.ApprovalStart
	self.GoalReached = false
	self.Caps = { Housing = 0, Jobs = 0, Shops = 0, ConnectedHouses = 0, PoweredHouses = 0, WateredHouses = 0, Disconnected = 0 }
	self.Metrics = { Workforce = 0, Employed = 0, Unemployment = 0, Staffing = 0, PowerCoverage = 1, WaterCoverage = 1, ApprovalTarget = self.Approval }
end

-- Atualiza capacidades sem crescer a população (feedback imediato após construir).
function PopulationService:Refresh(statuses)
	self.Caps = CityRules.Capacities(self.R.BuildingService:List(), statuses, Config.Buildings)
	local workforce = math.floor(self.Population * Config.Population.WorkforceRatio)
	local employed = math.min(workforce, self.Caps.Jobs)
	self.Metrics.Workforce = workforce
	self.Metrics.Employed = employed
	self.Metrics.Unemployment = workforce > 0 and (workforce - employed) / workforce or 0
	self.Metrics.Staffing = self.Caps.Jobs > 0 and employed / self.Caps.Jobs or 0
end

-- Uma hora de jogo.
function PopulationService:Step(statuses, isBroke)
	self.Caps = CityRules.Capacities(self.R.BuildingService:List(), statuses, Config.Buildings)
	local before = self.Population
	local pop, approval, metrics = CityRules.StepPopulation(
		{ Population = self.Population, Approval = self.Approval },
		self.Caps,
		Config.Population,
		isBroke
	)
	self.Population = pop
	self.Approval = approval
	self.Metrics = metrics
	self:_checkMilestones(before, pop)
end

function PopulationService:_checkMilestones(before, after)
	local events = self.R.EventService
	for _, m in ipairs(self.Milestones) do
		if before < m and after >= m then
			events:Log(string.format("A cidade chegou a %s habitantes!", Format.Number(m)), "good")
		end
	end
	local goal = Config.Game.PopulationGoal
	if not self.GoalReached and after >= goal then
		self.GoalReached = true
		events:Log(string.format("🏆 META ATINGIDA: %s habitantes!", Format.Number(goal)), "goal")
		events:Emit("GoalReached", after)
	end
end

function PopulationService:AdjustApproval(delta)
	self.Approval = math.clamp(self.Approval + delta, 0, 100)
	self.R.SimulationService:RequestBroadcast()
end

return PopulationService
