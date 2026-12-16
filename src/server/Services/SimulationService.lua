-- SimulationService: relógio da cidade e ciclo agrupado de simulação.
-- Um único laço (não por cidadão nem por construção) avança 1 hora de jogo por tick:
--   utilidades -> população/aprovação -> economia -> (diário) integridade -> envio de indicadores.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local Format = require(Shared:WaitForChild("Format"))
local CityRules = require(Shared:WaitForChild("Sim"):WaitForChild("CityRules"))

local SimulationService = {
	Name = "SimulationService",
	Implemented = true,
	LoopInterval = 0.25,
}

function SimulationService:Init(registry)
	self.R = registry
	self.StatsRemote = Net.Event("Stats")
	self.SpeedIndex = Config.Game.DefaultSpeedIndex
	-- Minutos desde a meia-noite do dia inicial (começa no horário configurado).
	self.GameMinutes = Config.Game.StartDate.Hour * 60
	self.Accumulator = 0
	self._refreshQueued = false
	self._broadcastQueued = false
end

function SimulationService:Start()
	self:RequestRefresh()
	task.spawn(function()
		while true do
			local dt = task.wait(self.LoopInterval)
			local speed = Config.Game.SpeedOptions[self.SpeedIndex] or 1
			if speed > 0 then
				self.Accumulator += dt * speed
				local hourSeconds = Config.Game.SecondsPerGameHour
				local steps = 0
				while self.Accumulator >= hourSeconds and steps < 4 do
					self.Accumulator -= hourSeconds
					steps += 1
					local ok, err = pcall(self.TickHour, self)
					if not ok then
						warn("[SimulationService] erro no tick: " .. tostring(err))
					end
				end
			end
		end
	end)
end

-- Minutos desde a meia-noite do dia inicial (com fração da hora corrente, para o relógio).
function SimulationService:GetGameMinutes()
	return self.GameMinutes + (self.Accumulator / Config.Game.SecondsPerGameHour) * 60
end

function SimulationService:GetSpeed()
	return Config.Game.SpeedOptions[self.SpeedIndex] or 1
end

function SimulationService:SetSpeed(index)
	if not Config.Game.SpeedOptions[index] then
		return false, "Velocidade inválida"
	end
	self.SpeedIndex = index
	self:Broadcast()
	local speed = Config.Game.SpeedOptions[index]
	return true, speed == 0 and "Simulação pausada" or ("Velocidade " .. speed .. "x")
end

function SimulationService:TickHour()
	self.GameMinutes += 60
	local R = self.R
	local _, statuses = R.UtilityService:Recompute()
	R.PopulationService:Step(statuses, R.EconomyService:IsBroke())
	R.EconomyService:Step(statuses, 1)

	if self.GameMinutes % (24 * 60) == 0 then
		local day = self.GameMinutes // (24 * 60)
		local income, expense = R.EconomyService:CloseDay()
		R.BuildingService:DailyIntegrity(R.EconomyService:IsBroke())
		local net = income - expense
		R.EventService:Log(
			string.format("Dia %d encerrado: %s%s", day, net >= 0 and "+" or "", Format.Money(net)),
			net >= 0 and "good" or "bad"
		)
		if R.EconomyService:IsBroke() then
			R.EventService:Log("Saldo negativo! As construções estão se deteriorando.", "bad")
		end
	end
	self:Broadcast()
end

-- Recalcula estados (sem avançar o relógio) uma vez por frame, mesmo com vários pedidos.
function SimulationService:RequestRefresh()
	if self._refreshQueued then
		return
	end
	self._refreshQueued = true
	task.defer(function()
		self._refreshQueued = false
		local R = self.R
		local _, statuses = R.UtilityService:Recompute()
		R.PopulationService:Refresh(statuses)
		R.EconomyService:Recalculate(statuses)
		self:Broadcast()
	end)
end

function SimulationService:RequestBroadcast()
	if self._broadcastQueued then
		return
	end
	self._broadcastQueued = true
	task.defer(function()
		self._broadcastQueued = false
		self:Broadcast()
	end)
end

function SimulationService:BuildStats()
	local R = self.R
	local pop = R.PopulationService
	local eco = R.EconomyService
	local totals = R.UtilityService.Totals
	local speed = self:GetSpeed()
	return {
		Balance = eco.Balance,
		IncomeDay = eco.IncomeDay,
		ExpenseDay = eco.ExpenseDay,
		Population = pop.Population,
		Goal = Config.Game.PopulationGoal,
		Housing = pop.Caps.Housing,
		Jobs = pop.Caps.Jobs,
		Employed = pop.Metrics.Employed,
		Unemployment = pop.Metrics.Unemployment,
		Approval = pop.Approval,
		PowerSupply = totals.PowerSupply,
		PowerDemand = totals.PowerDemand,
		WaterSupply = totals.WaterSupply,
		WaterDemand = totals.WaterDemand,
		Minutes = self:GetGameMinutes(),
		MinutesPerSecond = speed * 60 / Config.Game.SecondsPerGameHour,
		SpeedIndex = self.SpeedIndex,
		Speed = speed,
		Advice = CityRules.Advice(totals, pop.Caps, pop.Metrics, pop.Population, eco.Balance),
		Modifiers = R.UtilityService:GetActiveModifiers(),
		GoalReached = pop.GoalReached,
	}
end

function SimulationService:Broadcast()
	self.StatsRemote:FireAllClients(self:BuildStats())
end

-- Volta a cidade ao estado inicial (nova partida ou troca de prefeito).
function SimulationService:NewCity()
	local R = self.R
	R.BuildingService:ClearAll()
	R.RoadService:ClearUserRoads()
	R.EconomyService:Reset()
	R.PopulationService:Reset()
	R.UtilityService:Reset()
	R.EventService:ClearHistory()
	self.GameMinutes = Config.Game.StartDate.Hour * 60
	self.Accumulator = 0
	self.SpeedIndex = Config.Game.DefaultSpeedIndex
	R.BuildingService:PlaceCityHall()
	R.RoadService:RecomputeNow()
end

-- Envia o estado completo para todos (após carregar ou reiniciar).
function SimulationService:BroadcastReset()
	local R = self.R
	Net.Event("CityDelta"):FireAllClients({ Op = "reset", Snapshot = R.RemoteService:BuildSnapshot() })
	self:RequestRefresh()
end

return SimulationService
