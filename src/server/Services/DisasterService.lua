-- DisasterService (PREPARADO — NÃO IMPLEMENTADO NESTA FASE)
-- Futuro: incêndios, enchentes, terremotos etc., disparados por eventos ou pelo acaso,
-- danificando a integridade das construções. Nenhum desastre existe ainda: os eventos
-- externos desta fase usam apenas saldo, aprovação e energia/água.

local DisasterService = {
	Name = "DisasterService",
	Implemented = false,
	Status = "Pendente: desastres e danos às construções.",
	PlannedKinds = { "Incendio", "Enchente", "Terremoto", "Tornado" },
}

function DisasterService:Init(registry)
	self.R = registry
end

function DisasterService:ListAvailable()
	return {} -- nenhum desastre disponível nesta fase
end

function DisasterService:Trigger(_kind, _cx, _cz, _intensity)
	return false, "Desastres ainda não implementados"
end

return DisasterService
