-- MemoryService (PREPARADO — NÃO IMPLEMENTADO NESTA FASE)
-- Futuro: a cidade "lembra" de acontecimentos (sabotagens, ajudas, desastres) e isso
-- influencia aprovação e comportamento dos cidadãos. Nada aqui altera a simulação ainda.

local MemoryService = {
	Name = "MemoryService",
	Implemented = false,
	Status = "Pendente: memória coletiva de acontecimentos.",
}

function MemoryService:Init(registry)
	self.R = registry
end

-- Futuro: registrar um acontecimento. Hoje não faz nada e informa que não está implementado.
function MemoryService:Remember(_kind, _data)
	return false, "MemoryService não implementado"
end

function MemoryService:GetMood()
	return nil
end

return MemoryService
