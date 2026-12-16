-- CitizenService (PREPARADO — NÃO IMPLEMENTADO NESTA FASE)
-- A população é simulada como número agregado no PopulationService (sem NPC por habitante).
-- A população VISUAL é desenhada apenas no cliente (CrowdRenderer), com objetos reutilizados.
-- Este serviço deverá, no futuro, gerar perfis individuais por amostragem (nome, casa,
-- emprego, humor) sem instanciar um personagem por habitante.

local CitizenService = {
	Name = "CitizenService",
	Implemented = false,
	Status = "Pendente: perfis individuais de cidadãos por amostragem.",
}

function CitizenService:Init(registry)
	self.R = registry
end

-- Futuro: retorna uma amostra de perfis para exibição. Hoje retorna lista vazia.
function CitizenService:GetSample(_count)
	return {}
end

-- Resumo agregado (real) vindo do PopulationService.
function CitizenService:GetSummary()
	local pop = self.R.PopulationService
	return {
		Population = pop.Population,
		Employed = pop.Metrics.Employed,
		Workforce = pop.Metrics.Workforce,
	}
end

return CitizenService
