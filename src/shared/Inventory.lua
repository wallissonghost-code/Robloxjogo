-- Regras do inventário e dos slots, sem depender do Roblox (dá para testar fora dele).
-- perfil.slots guarda { ["1"] = chave do item, ... }; perfil.held é o item na mão.
local Items = require(script.Parent.Items)
local Rods = require(script.Parent.Rods)
local Catches = require(script.Parent.Catches)

local Inventory = { SLOTS = 5 }

function Inventory.count(profile: any, key: any): number
	local item = Items.get(key)
	if not item then
		return 0
	elseif item.kind == "rod" then
		return if profile.owned[item.id] then 1 else 0
	end
	return profile.bag[item.id] or 0
end

function Inventory.isSlot(slot: any): boolean
	return type(slot) == "number" and slot % 1 == 0 and slot >= 1 and slot <= Inventory.SLOTS
end

function Inventory.slotOf(profile: any, key: string): number?
	for slot = 1, Inventory.SLOTS do
		if profile.slots[tostring(slot)] == key then
			return slot
		end
	end
	return nil
end

local function freeSlot(profile: any): number?
	for slot = 1, Inventory.SLOTS do
		if not profile.slots[tostring(slot)] then
			return slot
		end
	end
	return nil
end

-- Põe o item no slot. Se ele já estava em outro, os dois trocam de lugar.
function Inventory.assign(profile: any, slot: any, key: any): boolean
	if not Inventory.isSlot(slot) or Inventory.count(profile, key) == 0 then
		return false
	end
	local previous = Inventory.slotOf(profile, key)
	if previous then
		profile.slots[tostring(previous)] = profile.slots[tostring(slot)]
	end
	profile.slots[tostring(slot)] = key
	Inventory.clean(profile)
	return true
end

function Inventory.unassign(profile: any, slot: any): boolean
	if not Inventory.isSlot(slot) or not profile.slots[tostring(slot)] then
		return false
	end
	profile.slots[tostring(slot)] = nil
	Inventory.clean(profile)
	return true
end

-- Garante um slot para o item: o dele, um livre, ou o do item que está na mão.
function Inventory.place(profile: any, key: string): boolean
	if Inventory.count(profile, key) == 0 then
		return false
	end
	if not Inventory.slotOf(profile, key) then
		local slot = freeSlot(profile) or (profile.held and Inventory.slotOf(profile, profile.held)) or Inventory.SLOTS
		profile.slots[tostring(slot)] = key
	end
	return true
end

-- Tira dos slots e da mão o que o jogador não possui mais.
function Inventory.clean(profile: any)
	local seen = {}
	for slot = 1, Inventory.SLOTS do
		local key = profile.slots[tostring(slot)]
		if key and (seen[key] or Inventory.count(profile, key) == 0) then
			profile.slots[tostring(slot)] = nil
		elseif key then
			seen[key] = true
		end
	end
	if profile.held and not seen[profile.held] then
		profile.held = nil
	end
end

-- Lê mochila e slots salvos. Quem jogava antes desta versão não tem esses campos:
-- as varas vão para os slots e os peixes antigos continuam contando no total.
function Inventory.restore(profile: any, saved: any)
	profile.bag = {}
	local listed = 0
	for id, amount in if type(saved.bag) == "table" then saved.bag else {} do
		if Catches.byId[id] and type(amount) == "number" and amount >= 1 and amount < math.huge then
			profile.bag[id] = math.floor(amount)
			listed += profile.bag[id]
		end
	end
	if listed > profile.bagCount then
		profile.bag = {} -- a lista não bate com o total salvo; o total é o que vale
	end

	profile.slots = {}
	if type(saved.slots) == "table" then
		for slot = 1, Inventory.SLOTS do
			local key = saved.slots[tostring(slot)]
			profile.slots[tostring(slot)] = if type(key) == "string" then key else nil
		end
	else
		profile.slots["1"] = "rod:" .. profile.equipped
		for i = #Rods.list, 1, -1 do
			local rod = Rods.list[i]
			local slot = freeSlot(profile)
			if slot and profile.owned[rod.id] and rod.id ~= profile.equipped then
				profile.slots[tostring(slot)] = "rod:" .. rod.id
			end
		end
	end
	profile.held = "rod:" .. profile.equipped
	Inventory.clean(profile)
end

-- Peixes de antes desta versão, guardados só como total.
function Inventory.unlisted(profile: any): number
	local listed = 0
	for _, amount in profile.bag do
		listed += amount
	end
	return math.max(0, profile.bagCount - listed)
end

return Inventory
