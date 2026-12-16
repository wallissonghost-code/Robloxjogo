-- Regras puras da simulação municipal (sem APIs do Roblox; testável fora do Studio).
-- Os serviços do servidor coletam o estado, chamam estas funções e aplicam o resultado.
--
-- Entrada comum "list": array de construções { Id, Type, Level, Integrity, Connected }.

local CityRules = {}

local function levelMult(levels, key, level)
	local t = levels[key]
	return t[level] or t[#t]
end
CityRules.LevelMult = levelMult

function CityRules.Efficiency(integrityCfg, integrity)
	return math.clamp(integrity / integrityCfg.FullEfficiencyAt, integrityCfg.MinEfficiency, 1)
end

-- Distribui energia e água por prioridade (prefeitura, utilidades, casas, comércio, indústria).
-- modifiers = { power = mult, water = mult } aplicados à produção.
-- Retorna totals, statuses[id] = { Powered, Watered, Functional }.
function CityRules.AllocateUtilities(list, buildingsCfg, modifiers)
	local defs, levels = buildingsCfg.Types, buildingsCfg.Levels
	local powerMult = modifiers and modifiers.power or 1
	local waterMult = modifiers and modifiers.water or 1
	local totals = { PowerSupply = 0, PowerDemand = 0, WaterSupply = 0, WaterDemand = 0, PowerUsed = 0, WaterUsed = 0 }
	local statuses = {}
	local consumers = {}

	for _, b in ipairs(list) do
		local def = defs[b.Type]
		if def and b.Connected then
			local eff = CityRules.Efficiency(buildingsCfg.Integrity, b.Integrity)
			local cap = levelMult(levels, "Capacity", b.Level)
			if def.PowerProduction then
				totals.PowerSupply += def.PowerProduction * cap * eff * powerMult
			end
			if def.WaterProduction then
				totals.WaterSupply += def.WaterProduction * cap * eff * waterMult
			end
			local cons = levelMult(levels, "Consumption", b.Level)
			local p = (def.PowerUse or 0) * cons
			local w = (def.WaterUse or 0) * cons
			totals.PowerDemand += p
			totals.WaterDemand += w
			table.insert(consumers, { b = b, def = def, p = p, w = w })
		else
			statuses[b.Id] = { Powered = false, Watered = false, Functional = false }
		end
	end

	table.sort(consumers, function(a, c)
		local pa, pc = a.def.Priority or 99, c.def.Priority or 99
		if pa ~= pc then
			return pa < pc
		end
		return a.b.Id < c.b.Id
	end)

	local remainingP, remainingW = totals.PowerSupply, totals.WaterSupply
	for _, c in ipairs(consumers) do
		local powered = c.p <= 0 or remainingP + 1e-6 >= c.p
		local watered = c.w <= 0 or remainingW + 1e-6 >= c.w
		if powered and c.p > 0 then
			remainingP -= c.p
		end
		if watered and c.w > 0 then
			remainingW -= c.w
		end
		statuses[c.b.Id] = { Powered = powered, Watered = watered, Functional = powered and watered }
	end
	totals.PowerUsed = totals.PowerSupply - remainingP
	totals.WaterUsed = totals.WaterSupply - remainingW
	return totals, statuses
end

-- Capacidades efetivas da cidade a partir dos estados de funcionamento.
function CityRules.Capacities(list, statuses, buildingsCfg)
	local defs, levels = buildingsCfg.Types, buildingsCfg.Levels
	local r = {
		Housing = 0,
		Jobs = 0,
		Shops = 0,
		ConnectedHouses = 0,
		PoweredHouses = 0,
		WateredHouses = 0,
		Disconnected = 0,
	}
	for _, b in ipairs(list) do
		local def = defs[b.Type]
		local st = statuses[b.Id]
		if def then
			if not b.Connected then
				r.Disconnected += 1
			end
			if def.Category == "residential" and b.Connected then
				r.ConnectedHouses += 1
				if st and st.Powered then
					r.PoweredHouses += 1
				end
				if st and st.Watered then
					r.WateredHouses += 1
				end
			end
			if st and st.Functional then
				local eff = CityRules.Efficiency(buildingsCfg.Integrity, b.Integrity)
				local cap = levelMult(levels, "Capacity", b.Level)
				r.Housing += (def.Residents or 0) * cap * eff
				r.Jobs += (def.Jobs or 0) * cap * eff
				if def.Category == "commercial" then
					r.Shops += 1
				end
			end
		end
	end
	r.Housing = math.floor(r.Housing)
	r.Jobs = math.floor(r.Jobs)
	return r
end

local function employment(population, caps, popCfg)
	local workforce = math.floor(population * popCfg.WorkforceRatio)
	local employed = math.min(workforce, caps.Jobs)
	local unemployment = workforce > 0 and (workforce - employed) / workforce or 0
	local staffing = caps.Jobs > 0 and employed / caps.Jobs or 0
	return workforce, employed, unemployment, staffing
end

-- Um passo (1 hora de jogo) de população e aprovação.
-- state = { Population, Approval }; isBroke = saldo negativo.
-- Retorna newPopulation, newApproval, metrics.
function CityRules.StepPopulation(state, caps, popCfg, isBroke)
	local pop = state.Population
	local _, _, unemployment = employment(pop, caps, popCfg)

	if pop < caps.Housing then
		local approvalFactor = math.clamp(state.Approval / 100, popCfg.MinApprovalFactor, 1)
		local jobFactor = math.clamp(1 - unemployment * popCfg.UnemploymentGrowthPenalty, popCfg.MinJobFactor, 1)
		local growth = (caps.Housing - pop) * popCfg.GrowthRatePerHour * approvalFactor * jobFactor
		growth = math.max(popCfg.MinGrowthPerHour, math.floor(growth + 0.5))
		pop = math.min(caps.Housing, pop + growth)
	elseif pop > caps.Housing then
		local leaving = math.max(1, math.ceil((pop - caps.Housing) * popCfg.LeaveRatePerHour))
		pop = math.max(caps.Housing, pop - leaving)
	end

	local workforce, employed, unemp, staffing = employment(pop, caps, popCfg)
	local powerCoverage = caps.ConnectedHouses > 0 and caps.PoweredHouses / caps.ConnectedHouses or 1
	local waterCoverage = caps.ConnectedHouses > 0 and caps.WateredHouses / caps.ConnectedHouses or 1

	local target = popCfg.ApprovalBase
		- popCfg.PowerShortagePenalty * (1 - powerCoverage)
		- popCfg.WaterShortagePenalty * (1 - waterCoverage)
		- popCfg.UnemploymentPenalty * unemp
	if state.Population > caps.Housing then
		target -= popCfg.HomelessPenalty
	end
	if isBroke then
		target -= popCfg.DebtPenalty
	end
	target = math.clamp(target, 0, 100)

	local approval = state.Approval
	local delta = target - approval
	local move = popCfg.ApprovalMovePerHour
	if math.abs(delta) <= move then
		approval = target
	else
		approval += (delta > 0 and move or -move)
	end

	return pop, approval, {
		Workforce = workforce,
		Employed = employed,
		Unemployment = unemp,
		Staffing = staffing,
		PowerCoverage = powerCoverage,
		WaterCoverage = waterCoverage,
		ApprovalTarget = target,
	}
end

-- Orçamento diário projetado (receitas e despesas por dia de jogo).
function CityRules.DailyBudget(list, statuses, population, approval, staffing, roadCount, buildingsCfg, economyCfg)
	local defs, levels = buildingsCfg.Types, buildingsCfg.Levels
	local compliance = economyCfg.ComplianceBase + economyCfg.ComplianceFromApproval * math.clamp(approval, 0, 100) / 100

	local shops = 0
	for _, b in ipairs(list) do
		local st = statuses[b.Id]
		local def = defs[b.Type]
		if def and def.Category == "commercial" and st and st.Functional then
			shops += 1
		end
	end
	local customerFactor = 1
	if shops > 0 then
		customerFactor = math.min(1, population / (shops * defs.Commerce.CustomersPerShop))
	end

	local b = {
		Residential = population * economyCfg.ResidentTaxPerDay * compliance,
		Commercial = 0,
		Industrial = 0,
		Maintenance = 0,
		Roads = roadCount * defs.Road.Maintenance,
		CustomerFactor = customerFactor,
	}
	for _, item in ipairs(list) do
		local def = defs[item.Type]
		if def then
			b.Maintenance += def.Maintenance * levelMult(levels, "Maintenance", item.Level)
			local st = statuses[item.Id]
			if st and st.Functional and def.TaxPerDay then
				local eff = CityRules.Efficiency(buildingsCfg.Integrity, item.Integrity)
				local value = def.TaxPerDay * levelMult(levels, "Capacity", item.Level) * eff * staffing * compliance
				if def.Category == "commercial" then
					b.Commercial += value * customerFactor
				elseif def.Category == "industrial" then
					b.Industrial += value
				end
			end
		end
	end
	local income = b.Residential + b.Commercial + b.Industrial
	local expense = b.Maintenance + b.Roads
	return income, expense, b
end

-- Integridade diária: cai com saldo negativo, recupera com manutenção em dia.
function CityRules.IntegrityStep(integrity, isBroke, integrityCfg, maxIntegrity)
	if isBroke then
		return math.max(0, integrity - integrityCfg.DecayPerDayWhenBroke)
	end
	return math.min(maxIntegrity, integrity + integrityCfg.RecoveryPerDay)
end

-- Custo para subir ao próximo nível (nil se já estiver no máximo).
function CityRules.UpgradeCost(def, level, buildingsCfg, maxLevel)
	if not def.Upgradable or level >= maxLevel then
		return nil
	end
	return math.floor(def.Cost * buildingsCfg.Levels.UpgradeCost[level + 1] + 0.5)
end

-- Dica curta para o prefeito (prioridade: o problema mais grave primeiro).
function CityRules.Advice(totals, caps, metrics, population, balance)
	if balance < 0 then
		return "Saldo negativo: as construções estão se deteriorando."
	end
	if caps.Disconnected > 0 then
		return "Há construções sem acesso à estrada."
	end
	if totals.PowerDemand > totals.PowerSupply + 1e-6 then
		return "Energia insuficiente: construa uma usina."
	end
	if totals.WaterDemand > totals.WaterSupply + 1e-6 then
		return "Água insuficiente: construa um reservatório."
	end
	if metrics.Unemployment > 0.15 then
		return "Desemprego alto: construa comércios e indústrias."
	end
	if population >= caps.Housing then
		return "Moradias lotadas: construa residências."
	end
	return "Cidade estável."
end

return CityRules
