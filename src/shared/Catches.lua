-- O que pode sair do lago e como a sorte da vara muda as chances.
-- peso final = weight * sorte ^ power (quanto mais raro, mais a sorte ajuda).
local Catches = {}

Catches.rarities = {
	{ id = "comum", name = "Comum", weight = 60, power = 0, color = { 200, 205, 210 } },
	{ id = "incomum", name = "Incomum", weight = 25, power = 0.35, color = { 95, 215, 110 } },
	{ id = "raro", name = "Raro", weight = 10, power = 0.7, color = { 75, 160, 255 } },
	{ id = "epico", name = "Épico", weight = 4, power = 1, color = { 185, 100, 255 } },
	{ id = "lendario", name = "Lendário", weight = 0.9, power = 1.25, color = { 255, 185, 40 }, announce = true },
	{ id = "mitico", name = "Mítico", weight = 0.1, power = 1.5, color = { 255, 75, 110 }, announce = true },
}

Catches.items = {
	comum = {
		{ id = "bota", name = "Bota Velha", value = 5, kg = { 0.5, 1.5 } },
		{ id = "lambari", name = "Lambari", value = 9, kg = { 0.1, 0.4 } },
		{ id = "tilapia", name = "Tilápia", value = 14, kg = { 0.6, 3 } },
	},
	incomum = {
		{ id = "camarao", name = "Camarão Bombado", value = 30, kg = { 0.3, 1 } },
		{ id = "tucunare", name = "Tucunaré", value = 38, kg = { 2, 8 } },
		{ id = "caranguejo", name = "Caranguejo Bravo", value = 46, kg = { 0.5, 2 } },
	},
	raro = {
		{ id = "baiacu", name = "Baiacu Estressado", value = 105, kg = { 1, 5 } },
		{ id = "dourado", name = "Dourado", value = 125, kg = { 5, 20 } },
		{ id = "televisao", name = "TV de Tubo", value = 145, kg = { 12, 30 } },
	},
	epico = {
		{ id = "polvo", name = "Polvo Ladrão", value = 400, kg = { 8, 40 } },
		{ id = "pirarucu", name = "Pirarucu Gigante", value = 480, kg = { 80, 200 } },
	},
	lendario = {
		{ id = "tubarao", name = "Tubarão de Água Doce", value = 1800, kg = { 200, 900 } },
		{ id = "bau", name = "Baú Afundado", value = 2300, kg = { 60, 150 } },
	},
	mitico = {
		{ id = "dragao", name = "Dragão do Lago", value = 11000, kg = { 1500, 5000 } },
		{ id = "coroa", name = "Coroa do Rei do Mar", value = 13000, kg = { 3, 9 } },
	},
}

Catches.byId = {} :: { [string]: any }
for _, rarity in Catches.rarities do
	for _, item in (Catches.items :: any)[rarity.id] do
		Catches.byId[item.id] = { id = item.id, name = item.name, rarity = rarity }
	end
end

-- Chance (0 a 1) de cada raridade, na ordem de Catches.rarities.
function Catches.chances(luck: number): { number }
	local result, total = {}, 0
	for i, rarity in Catches.rarities do
		result[i] = rarity.weight * luck ^ rarity.power
		total += result[i]
	end
	for i in result do
		result[i] /= total
	end
	return result
end

-- random01: função que devolve um número de 0 (incluso) a 1 (excluso).
function Catches.roll(luck: number, random01: () -> number)
	local chances = Catches.chances(luck)
	local pick, index = random01(), 1
	for i, chance in chances do
		index = i
		pick -= chance
		if pick < 0 then
			break
		end
	end
	local rarity = Catches.rarities[index]
	local pool = (Catches.items :: any)[rarity.id]
	local item = pool[math.floor(random01() * #pool) + 1]
	local size = random01()
	return {
		id = item.id,
		name = item.name,
		rarity = rarity.name,
		color = rarity.color,
		announce = rarity.announce == true,
		kg = math.floor((item.kg[1] + (item.kg[2] - item.kg[1]) * size) * 10 + 0.5) / 10,
		value = math.max(1, math.floor(item.value * (0.8 + 0.7 * size) + 0.5)),
	}
end

return Catches
