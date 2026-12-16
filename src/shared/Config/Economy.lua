-- Economia municipal. Valores por dia de jogo; aplicados proporcionalmente a cada hora.

local Economy = {
	StartBalance = 50000, -- saldo inicial configurável

	ResidentTaxPerDay = 8, -- imposto por morador por dia
	-- Arrecadação efetiva = bruto * (ComplianceBase + ComplianceFromApproval * aprovação/100)
	ComplianceBase = 0.7,
	ComplianceFromApproval = 0.3,

	-- Sem saldo não é possível construir. Com saldo negativo as construções se degradam.
	AllowNegativeSpending = false,
}

return Economy
