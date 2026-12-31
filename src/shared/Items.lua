-- Cada item do inventário tem uma chave: "rod:<vara>" ou "catch:<pescado>".
local Rods = require(script.Parent.Rods)
local Catches = require(script.Parent.Catches)

local Items = {}

export type Item = {
	key: string,
	kind: string, -- "rod" ou "catch"
	id: string,
	name: string,
	detail: string, -- raridade do pescado ou sorte da vara
	color: { number },
}

local cache: { [string]: Item } = {}

for _, rod in Rods.list do
	cache["rod:" .. rod.id] = {
		key = "rod:" .. rod.id,
		kind = "rod",
		id = rod.id,
		name = rod.name,
		detail = `Sorte {(string.gsub(tostring(rod.luck), "%.", ","))}x`,
		color = { 111, 208, 140 },
	}
end
for id, item in Catches.byId do
	cache["catch:" .. id] = {
		key = "catch:" .. id,
		kind = "catch",
		id = id,
		name = item.name,
		detail = item.rarity.name,
		color = item.rarity.color,
	}
end

function Items.get(key: any): Item?
	return if type(key) == "string" then cache[key] else nil
end

return Items
