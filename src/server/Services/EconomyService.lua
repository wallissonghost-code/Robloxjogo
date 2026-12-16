-- EconomyService: saldo municipal, receitas tributárias, custos e manutenção.
-- A cada hora de jogo aplica 1/24 do orçamento diário projetado por CityRules.DailyBudget.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local CityRules = require(Shared:WaitForChild("Sim"):WaitForChild("CityRules"))

local EconomyService = {
	Name = "EconomyService",
	Implemented = true,
}

function EconomyService:Init(registry)
	self.R = registry
	self:Reset()
end

function EconomyService:Reset()
	self.Balance = Config.Economy.StartBalance
	self.IncomeDay = 0
	self.ExpenseDay = 0
	self.Breakdown = {}
	self.TodayIncome = 0
	self.TodayExpense = 0
	self.YesterdayNet = 0
end

function EconomyService:IsBroke()
	return self.Balance < 0
end

function EconomyService:CanAfford(amount)
	return Config.Economy.AllowNegativeSpending or self.Balance >= amount
end

function EconomyService:TrySpend(amount)
	if type(amount) ~= "number" or amount ~= amount or amount < 0 then
		return false
	end
	if not self:CanAfford(amount) then
		return false
	end
	self.Balance -= amount
	self.R.SimulationService:RequestBroadcast()
	return true
end

function EconomyService:Add(amount)
	if type(amount) ~= "number" or amount ~= amount or amount <= 0 then
		return
	end
	self.Balance += amount
	self.R.SimulationService:RequestBroadcast()
end

-- Retirada externa (sabotagem): nunca deixa o saldo abaixo de zero por conta própria.
function EconomyService:Remove(amount)
	if type(amount) ~= "number" or amount ~= amount or amount <= 0 then
		return 0
	end
	local taken = math.min(amount, math.max(0, self.Balance))
	self.Balance -= taken
	self.R.SimulationService:RequestBroadcast()
	return taken
end

-- Recalcula a projeção diária sem mover o relógio.
function EconomyService:Recalculate(statuses)
	local buildings = self.R.BuildingService:List()
	local pop = self.R.PopulationService
	local staffing = pop.Metrics and pop.Metrics.Staffing or 0
	local income, expense, breakdown = CityRules.DailyBudget(
		buildings,
		statuses,
		pop.Population,
		pop.Approval,
		staffing,
		self.R.RoadService:GetUserRoadCount(),
		Config.Buildings,
		Config.Economy
	)
	self.IncomeDay = income
	self.ExpenseDay = expense
	self.Breakdown = breakdown
end

-- Aplica `hours` horas de receitas e despesas.
function EconomyService:Step(statuses, hours)
	self:Recalculate(statuses)
	local income = self.IncomeDay * hours / 24
	local expense = self.ExpenseDay * hours / 24
	self.Balance += income - expense
	self.TodayIncome += income
	self.TodayExpense += expense
end

-- Fecha o dia contábil e retorna receitas e despesas do dia.
function EconomyService:CloseDay()
	local income, expense = self.TodayIncome, self.TodayExpense
	self.YesterdayNet = income - expense
	self.TodayIncome = 0
	self.TodayExpense = 0
	return income, expense
end

return EconomyService
