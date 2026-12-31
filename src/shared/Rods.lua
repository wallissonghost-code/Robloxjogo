-- As 12 varas, da mais barata para a mais cara. Mais cara = mais sorte.
-- effect: "spark" solta partículas; glow: luz em volta da vara;
-- emblem: símbolo desenhado junto do ícone.
local list = {
	{ id = "bambu", name = "Vara de Bambu", price = 0, luck = 1, color = { 196, 170, 95 }, accent = { 110, 140, 60 }, material = "Wood" },
	{ id = "madeira", name = "Vara de Madeira", price = 150, luck = 1.5, color = { 124, 78, 42 }, accent = { 70, 44, 25 }, material = "Wood" },
	{ id = "pescador", name = "Vara do Pescador", price = 500, luck = 2, color = { 40, 110, 190 }, accent = { 235, 235, 235 }, material = "SmoothPlastic" },
	{ id = "fibra", name = "Vara de Fibra", price = 1500, luck = 3, color = { 35, 38, 45 }, accent = { 60, 200, 110 }, material = "SmoothPlastic" },
	{ id = "aco", name = "Vara de Aço", price = 4000, luck = 4.5, color = { 165, 175, 190 }, accent = { 70, 80, 95 }, material = "Metal" },
	{ id = "dourada", name = "Vara Dourada", price = 10000, luck = 6.5, color = { 255, 196, 40 }, accent = { 150, 95, 15 }, material = "Metal" },
	{ id = "gelo", name = "Vara de Gelo", price = 25000, luck = 9, color = { 150, 225, 255 }, accent = { 240, 250, 255 }, material = "Ice", glow = true, emblem = "e_frost" },
	{ id = "fogo", name = "Vara de Fogo", price = 60000, luck = 13, color = { 255, 90, 25 }, accent = { 255, 205, 60 }, material = "Neon", glow = true, effect = "spark", emblem = "e_flame" },
	{ id = "trovao", name = "Vara do Trovão", price = 130000, luck = 18, color = { 255, 240, 90 }, accent = { 60, 70, 170 }, material = "Neon", glow = true, effect = "spark", emblem = "e_bolt" },
	{ id = "fantasma", name = "Vara Fantasma", price = 280000, luck = 25, color = { 170, 255, 215 }, accent = { 40, 110, 95 }, material = "Neon", glow = true, effect = "spark", emblem = "e_ghost" },
	{ id = "galactica", name = "Vara Galáctica", price = 600000, luck = 35, color = { 150, 70, 255 }, accent = { 255, 90, 215 }, material = "Neon", glow = true, effect = "spark", emblem = "e_star" },
	{ id = "reidomar", name = "Vara do Rei do Mar", price = 1200000, luck = 50, color = { 0, 215, 200 }, accent = { 255, 205, 60 }, material = "Neon", glow = true, effect = "spark", emblem = "e_crown" },
}

local byId = {}
for _, rod in list do
	byId[rod.id] = rod
end

return { list = list, byId = byId, starter = "bambu" }
