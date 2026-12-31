-- Medidas e tempos usados pelo servidor e pelo cliente.
return {
	LAKE_CENTER = Vector3.new(0, 0, -90),
	LAKE_RADIUS = 60,
	SHORE_RANGE = 12, -- distância máxima da margem para conseguir pescar
	MIN_ABOVE_WATER = 2, -- altura do personagem acima da água (dentro dela não pesca)
	MAX_ABOVE_WATER = 14,

	SLOTS = 5,
	WATER_Y = -2,

	SHOP_POSITION = Vector3.new(32, 0, -8),
	SHOP_RANGE = 26,

	BITE_MIN = 1.8,
	BITE_MAX = 4.5,
	REEL_WINDOW = 1.8, -- tempo para puxar depois que fisga
	LATENCY_GRACE = 0.4,
	MAX_WALK_WHILE_FISHING = 10,
}
