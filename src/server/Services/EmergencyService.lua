-- EmergencyService (PREPARADO — NÃO IMPLEMENTADO NESTA FASE)
-- Futuro: bombeiros, polícia e hospitais respondendo a desastres e ocorrências,
-- com cobertura por área e custos de manutenção próprios.

local EmergencyService = {
	Name = "EmergencyService",
	Implemented = false,
	Status = "Pendente: serviços de emergência.",
}

function EmergencyService:Init(registry)
	self.R = registry
end

function EmergencyService:Dispatch(_kind, _target)
	return false, "Serviços de emergência ainda não implementados"
end

function EmergencyService:GetCoverage(_cx, _cz)
	return 0
end

return EmergencyService
