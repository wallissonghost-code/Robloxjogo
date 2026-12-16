-- Eventos externos (futura integração com TikTok LIVE).
-- Nesta fase só existe a fonte "dev_panel" (simulação gratuita pelo desenvolvedor).
-- Cada tipo usa apenas sistemas que já funcionam: saldo, aprovação e modificadores de energia/água.

local LiveEvents = {}

LiveEvents.Schema = {
	MaxIdLength = 64,
	MaxNameLength = 24,
	MaxGiftValue = 100000,
	MaxClockSkewSeconds = 24 * 3600, -- timestamp aceito até 24 h de diferença
}

LiveEvents.Limits = {
	DedupeTtlSeconds = 15 * 60, -- IDs já vistos ficam bloqueados por 15 min
	DedupeMaxEntries = 5000,
	QueueMaxLength = 100,
	ProcessIntervalSeconds = 0.5, -- um evento processado a cada intervalo
	ViewerWindowSeconds = 10, -- janela do limite por espectador
	ViewerMaxPerWindow = 3,
	SabotageCooldownSeconds = 20, -- intervalo mínimo entre sabotagens do mesmo tipo
	MaxRetries = 2,
	DeadLetterMax = 50,
}

-- Kind: "ajuda" ou "sabotagem"
--   Money          dinheiro = clamp(Base + Valor * PerGift, Min, Max) (negativo = retira)
--   MaxBalanceShare retirada máxima como fração do saldo positivo
--   Approval       variação direta na aprovação (+ Valor * ApprovalPerGift, limitado)
--   Utility        modificador temporário de produção ("power" ou "water")
LiveEvents.Types = {
	DOACAO = {
		Label = "Doação para a prefeitura",
		Kind = "ajuda",
		Money = { Base = 500, PerGift = 50, Min = 100, Max = 20000 },
	},
	APOIO_POPULAR = {
		Label = "Apoio popular",
		Kind = "ajuda",
		Approval = { Base = 4, PerGift = 0.1, Max = 15 },
	},
	ENERGIA_EXTRA = {
		Label = "Turbo nas usinas",
		Kind = "ajuda",
		Utility = { Resource = "power", Multiplier = 1.5, DurationHours = 24 },
	},
	APAGAO = {
		Label = "Sabotagem: apagão",
		Kind = "sabotagem",
		Utility = { Resource = "power", Multiplier = 0.5, DurationHours = 6 },
	},
	SECA = {
		Label = "Sabotagem: seca",
		Kind = "sabotagem",
		Utility = { Resource = "water", Multiplier = 0.5, DurationHours = 6 },
	},
	DESVIO_VERBA = {
		Label = "Sabotagem: desvio de verba",
		Kind = "sabotagem",
		Money = { Base = -300, PerGift = -30, Min = -15000, Max = -50 },
		MaxBalanceShare = 0.1,
	},
	PROTESTO = {
		Label = "Sabotagem: protesto",
		Kind = "sabotagem",
		Approval = { Base = -6, PerGift = -0.1, Max = 15 },
	},
}

LiveEvents.Order = { "DOACAO", "APOIO_POPULAR", "ENERGIA_EXTRA", "APAGAO", "SECA", "DESVIO_VERBA", "PROTESTO" }

-- Modificadores de utilidade combinados ficam entre estes limites.
LiveEvents.UtilityMultiplierClamp = { 0.25, 2 }

-- Quem pode usar o painel de testes: Studio, dono do jogo (CreatorId) e esta lista.
LiveEvents.DeveloperUserIds = {}

return LiveEvents
