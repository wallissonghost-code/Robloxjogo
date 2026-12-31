-- Carrega e salva o progresso (moedas, varas e mochila de peixes).
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rods = require(Shared.Rods)
local Inventory = require(Shared.Inventory)

local PlayerData = {}

export type Profile = {
	coins: number,
	owned: { [string]: boolean },
	equipped: string,
	bagCount: number,
	bagValue: number,
	found: { [string]: boolean },
	bag: { [string]: number }, -- quantidade de cada pescado
	slots: { [string]: string }, -- hotbar: { ["1"] = chave do item }
	held: string?, -- item na mão
}

local profiles: { [Player]: Profile } = {}
local canSave: { [Player]: boolean } = {}
local saving = 0

local storeOk, store = pcall(function()
	return DataStoreService:GetDataStore("PescaProibida_v1")
end)

local function retry(fn: () -> any): (boolean, any)
	local ok, result
	for attempt = 1, 4 do
		ok, result = pcall(fn)
		if ok then
			return true, result
		end
		if attempt < 4 then
			task.wait(attempt)
		end
	end
	warn("[Dados]", result)
	return false, result
end

local function number(value: any): number
	if type(value) == "number" and value == value and value >= 0 and value < math.huge then
		return math.floor(value)
	end
	return 0
end

local function fromSaved(saved: any): Profile
	saved = if type(saved) == "table" then saved else {}
	local profile: Profile = {
		coins = number(saved.coins),
		owned = { [Rods.starter] = true },
		equipped = Rods.starter,
		bagCount = number(saved.bagCount),
		bagValue = number(saved.bagValue),
		found = {},
		bag = {},
		slots = {},
		held = nil,
	}
	for id in if type(saved.owned) == "table" then saved.owned else {} do
		if Rods.byId[id] then
			profile.owned[id] = true
		end
	end
	for id in if type(saved.found) == "table" then saved.found else {} do
		profile.found[id] = true
	end
	if profile.owned[saved.equipped] then
		profile.equipped = saved.equipped
	end
	Inventory.restore(profile, saved)
	return profile
end

-- Devolve o perfil e se ele pode ser salvo. Se a leitura falhar, o jogador joga
-- com dados temporários que nunca sobrescrevem o progresso verdadeiro.
function PlayerData.load(player: Player): (Profile?, boolean)
	local ok, saved = false, nil
	if storeOk then
		ok, saved = retry(function()
			return store:GetAsync("p_" .. player.UserId)
		end)
	end
	if player.Parent ~= Players then
		return nil, false
	end
	local profile = fromSaved(if ok then saved else nil)
	profiles[player] = profile
	canSave[player] = ok
	return profile, ok
end

function PlayerData.get(player: Player): Profile?
	return profiles[player]
end

local function save(player: Player, profile: Profile)
	if not canSave[player] then
		return
	end
	saving += 1
	retry(function()
		return store:UpdateAsync("p_" .. player.UserId, function()
			return profile
		end)
	end)
	saving -= 1
end

function PlayerData.release(player: Player)
	local profile = profiles[player]
	if profile then
		profiles[player] = nil
		save(player, profile)
	end
	canSave[player] = nil
end

function PlayerData.start()
	task.spawn(function()
		while true do
			task.wait(120)
			for player, profile in table.clone(profiles) do
				if profiles[player] then
					task.spawn(save, player, profile)
				end
			end
		end
	end)
	game:BindToClose(function()
		for player in table.clone(profiles) do
			task.spawn(PlayerData.release, player)
		end
		local limit = os.clock() + 25
		while saving > 0 and os.clock() < limit do
			task.wait(0.1)
		end
	end)
end

return PlayerData
