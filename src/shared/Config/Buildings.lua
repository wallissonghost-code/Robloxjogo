-- Definições das construções. Todos os números de balanceamento ficam aqui.
--   Cost          custo de construção ($)
--   Maintenance   manutenção por dia de jogo ($)
--   Size          { largura, profundidade } em células (antes da rotação)
--   Residents     capacidade de moradores
--   Jobs          vagas de emprego
--   PowerUse / WaterUse               consumo (unidades)
--   PowerProduction / WaterProduction produção (unidades)
--   TaxPerDay     arrecadação diária com funcionamento pleno ($)
--   Priority      ordem de atendimento de energia/água (menor = primeiro)
--   Color         { r, g, b } cor base do modelo low-poly

local Buildings = {}

Buildings.Order = { "Road", "House", "Commerce", "Industry", "PowerPlant", "WaterTower" }

Buildings.Types = {
	Road = {
		Id = "Road",
		Name = "Estrada",
		ShortName = "Estrada",
		Icon = "🛣️",
		Category = "infra",
		Cost = 25,
		Maintenance = 0.5,
		Size = { 1, 1 },
		Buildable = true,
		Demolishable = true,
		Upgradable = false,
		MaxIntegrity = 100,
		Color = { 70, 74, 82 },
	},
	House = {
		Id = "House",
		Name = "Residência",
		ShortName = "Residência",
		Icon = "🏠",
		Category = "residential",
		Cost = 1200,
		Maintenance = 12,
		Size = { 2, 2 },
		Residents = 12,
		Jobs = 0,
		PowerUse = 2,
		WaterUse = 2,
		Priority = 4,
		Buildable = true,
		Demolishable = true,
		Upgradable = true,
		MaxIntegrity = 100,
		Color = { 120, 190, 110 },
	},
	Commerce = {
		Id = "Commerce",
		Name = "Comércio",
		ShortName = "Comércio",
		Icon = "🏪",
		Category = "commercial",
		Cost = 2500,
		Maintenance = 30,
		Size = { 2, 2 },
		Jobs = 10,
		PowerUse = 4,
		WaterUse = 2,
		TaxPerDay = 260,
		CustomersPerShop = 40, -- moradores necessários por comércio para faturamento pleno
		Priority = 5,
		Buildable = true,
		Demolishable = true,
		Upgradable = true,
		MaxIntegrity = 100,
		Color = { 90, 150, 220 },
	},
	Industry = {
		Id = "Industry",
		Name = "Indústria",
		ShortName = "Indústria",
		Icon = "🏭",
		Category = "industrial",
		Cost = 5000,
		Maintenance = 60,
		Size = { 3, 3 },
		Jobs = 25,
		PowerUse = 10,
		WaterUse = 6,
		TaxPerDay = 520,
		Priority = 6,
		Buildable = true,
		Demolishable = true,
		Upgradable = true,
		MaxIntegrity = 100,
		Color = { 225, 180, 70 },
	},
	PowerPlant = {
		Id = "PowerPlant",
		Name = "Usina elétrica",
		ShortName = "Usina",
		Icon = "⚡",
		Category = "utility",
		Cost = 12000,
		Maintenance = 250,
		Size = { 4, 4 },
		Jobs = 12,
		PowerProduction = 160,
		WaterUse = 4,
		Priority = 2,
		Buildable = true,
		Demolishable = true,
		Upgradable = true,
		MaxIntegrity = 100,
		Color = { 235, 120, 60 },
	},
	WaterTower = {
		Id = "WaterTower",
		Name = "Reservatório de água",
		ShortName = "Água",
		Icon = "💧",
		Category = "utility",
		Cost = 8000,
		Maintenance = 160,
		Size = { 3, 3 },
		Jobs = 6,
		WaterProduction = 120,
		PowerUse = 6,
		Priority = 3,
		Buildable = true,
		Demolishable = true,
		Upgradable = true,
		MaxIntegrity = 100,
		Color = { 70, 180, 230 },
	},
	CityHall = {
		Id = "CityHall",
		Name = "Prefeitura",
		ShortName = "Prefeitura",
		Icon = "🏛️",
		Category = "civic",
		Cost = 0,
		Maintenance = 80,
		Size = { 4, 4 },
		Jobs = 12,
		PowerUse = 4,
		WaterUse = 2,
		Priority = 1,
		Buildable = false,
		Demolishable = false,
		Upgradable = false,
		Unique = true,
		MaxIntegrity = 100,
		Color = { 240, 235, 220 },
	},
}

-- Multiplicadores por nível (índice = nível).
Buildings.Levels = {
	Capacity = { 1, 1.6, 2.2 }, -- moradores, empregos, produção, arrecadação
	Consumption = { 1, 1.35, 1.7 }, -- energia e água
	Maintenance = { 1, 1.3, 1.6 },
	UpgradeCost = { 0, 0.8, 1.2 }, -- fração do custo base para chegar ao nível
}

-- Integridade (0–100) reduz a eficiência abaixo deste valor.
Buildings.Integrity = {
	FullEfficiencyAt = 70,
	MinEfficiency = 0.3,
	DecayPerDayWhenBroke = 6, -- perda diária quando o saldo está negativo
	RecoveryPerDay = 3, -- recuperação diária com manutenção em dia
}

return Buildings
