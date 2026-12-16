-- Configuração geral da partida: mapa, relógio, metas e limites.
-- Valores puros (sem APIs do Roblox) para poderem ser testados fora do Studio.

local Game = {
	-- Mapa plano de 2048 x 2048 studs dividido em células de 8 studs.
	MapSize = 2048,
	CellSize = 8,
	GridSize = 256, -- MapSize / CellSize
	GroundTop = 0, -- altura (Y) do topo do terreno

	PopulationGoal = 1000,

	-- Relógio da simulação. Um "tick" de simulação = 1 hora de jogo.
	SecondsPerGameHour = 3, -- na velocidade 1x (1 dia = 72 s reais)
	SpeedOptions = { 0, 1, 2, 4 }, -- 0 = pausado
	DefaultSpeedIndex = 2,
	StartDate = { Year = 2027, Month = 1, Day = 1, Hour = 8 },

	-- Prefeitura inicial (4 x 4 células) e estrada de acesso vinda da borda sul.
	CityHall = { CX = 126, CZ = 118, Rot = 0 },
	EntranceRoad = { X = 128, FromZ = 122, ToZ = 255 },

	-- Construção
	MaxRoadSegment = 64, -- células por arraste de estrada
	DemolishRefund = 0.5, -- fração do custo devolvida ao demolir
	MaxLevel = 3,

	-- Segurança das requisições do cliente
	RequestsPerSecond = 12,
	RequestBurst = 20,

	-- Mayor: primeiro jogador do servidor. Demais jogadores são espectadores.
	SpectatorsCanBuild = false,

	-- Salvamento (DataStore). Requer "Enable Studio Access to API Services" no Studio.
	Persistence = {
		Enabled = true,
		DataStoreName = "PrefeitoVsChat_City_v1",
		AutosaveSeconds = 120,
		SchemaVersion = 1,
	},
}

return Game
