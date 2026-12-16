-- Regras de crescimento populacional e aprovação do prefeito.

local Population = {
	WorkforceRatio = 0.55, -- fração dos moradores que procura emprego

	-- Crescimento por hora = vagas livres * GrowthRatePerHour * atratividade (mínimo MinGrowthPerHour)
	GrowthRatePerHour = 0.1,
	MinGrowthPerHour = 1,
	-- Saída por hora quando há mais moradores do que moradias funcionando
	LeaveRatePerHour = 0.25,

	-- Atratividade
	MinApprovalFactor = 0.2, -- aprovação 0% ainda atrai 20% do ritmo
	UnemploymentGrowthPenalty = 1.5, -- 40% de desemprego => crescimento x0.4
	MinJobFactor = 0.15,

	-- Aprovação (0–100)
	ApprovalStart = 60,
	ApprovalBase = 68,
	ApprovalMovePerHour = 1.5, -- quanto a aprovação anda em direção à meta por hora
	PowerShortagePenalty = 25, -- casas sem energia (proporcional)
	WaterShortagePenalty = 25, -- casas sem água (proporcional)
	UnemploymentPenalty = 40, -- proporcional à taxa de desemprego
	HomelessPenalty = 10, -- quando há moradores sem moradia funcionando
	DebtPenalty = 15, -- saldo negativo
}

return Population
