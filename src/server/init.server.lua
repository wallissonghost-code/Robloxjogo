-- Ponto de entrada do servidor: liga cenário, dados, pesca e loja.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Rods = require(Shared.Rods)
local Items = require(Shared.Items)
local Inventory = require(Shared.Inventory)
local World = require(script.World)
local PlayerData = require(script.PlayerData)
local Fishing = require(script.Fishing)
local Hands = require(script.Hands)

local remote = Instance.new("RemoteEvent")
remote.Name = "PescaRemote"
remote.Parent = ReplicatedStorage

local shopPrompt = World.build()

local function notifier(player: Player): (string, any?) -> ()
	return function(event, data)
		if player.Parent == Players then
			remote:FireClient(player, event, data)
		end
	end
end

local function sync(player: Player)
	local profile = PlayerData.get(player)
	if not profile then
		return
	end
	local stats = player:FindFirstChild("leaderstats")
	local coins = stats and stats:FindFirstChild("Moedas")
	if coins and coins:IsA("IntValue") then
		coins.Value = profile.coins
	end
	remote:FireClient(player, "State", {
		coins = profile.coins,
		owned = profile.owned,
		equipped = profile.equipped,
		bagCount = profile.bagCount,
		bagValue = profile.bagValue,
		bag = profile.bag,
		unlisted = Inventory.unlisted(profile),
		slots = profile.slots,
		held = profile.held,
	})
end

local function nearShop(player: Player): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return root ~= nil and root:IsA("BasePart") and (root.Position - Config.SHOP_POSITION).Magnitude <= Config.SHOP_RANGE
end

local actions: { [string]: (Player, PlayerData.Profile, any) -> () } = {}

function actions.Ready(player)
	sync(player)
end

-- Interrompe a pesca, se houver, e avisa o cliente.
local function stopFishing(player: Player, message: string?)
	if Fishing.isActive(player) then
		Fishing.cancel(player)
		remote:FireClient(player, "End", message)
	end
end

-- Deixa na mão o que está em profile.held e atualiza o cliente.
local function applyHeld(player: Player, profile: PlayerData.Profile)
	local item = Items.get(profile.held)
	if item and item.kind == "rod" then
		profile.equipped = item.id
	end
	if not profile.held or not Hands.isHolding(player, profile.held) then
		stopFishing(player)
		Hands.set(player, profile.held)
	end
	sync(player)
end

-- Seleciona um slot; selecionar de novo guarda o item.
function actions.Slot(player, profile, slot)
	if not Inventory.isSlot(slot) then
		return
	end
	local key = profile.slots[tostring(slot)]
	if key then
		profile.held = if profile.held == key then nil else key
	end
	applyHeld(player, profile)
end

-- Botão "Equipar"/"Guardar" da mochila.
function actions.Hold(player, profile, key)
	if profile.held == key then
		profile.held = nil
	elseif Inventory.place(profile, key) then
		profile.held = key
	end
	applyHeld(player, profile)
end

function actions.Assign(player, profile, data)
	if type(data) == "table" then
		Inventory.assign(profile, data.slot, data.key)
	end
	applyHeld(player, profile)
end

function actions.Unassign(player, profile, slot)
	Inventory.unassign(profile, slot)
	applyHeld(player, profile)
end

function actions.Cast(player, profile)
	local item = Items.get(profile.held)
	if item and item.kind == "rod" then
		Fishing.cast(player, item.key, notifier(player))
	else
		remote:FireClient(player, "Toast", "Equipe uma vara para pescar.")
	end
end

function actions.Cancel(player)
	stopFishing(player, "Pesca cancelada.")
end

function actions.Reel(player, profile)
	local catch = Fishing.reel(player, Rods.byId[profile.equipped].luck, notifier(player))
	if not catch then
		return
	end
	local isNew = not profile.found[catch.id]
	profile.found[catch.id] = true
	profile.bag[catch.id] = (profile.bag[catch.id] or 0) + 1
	profile.bagCount += 1
	profile.bagValue += catch.value
	remote:FireClient(player, "Caught", catch, isNew)
	if catch.announce then
		remote:FireAllClients("Toast", `{player.DisplayName} pescou {catch.name} ({catch.rarity})!`)
	end
	sync(player)
end

function actions.Buy(player, profile, rodId)
	local rod = type(rodId) == "string" and Rods.byId[rodId]
	if not rod or profile.owned[rod.id] or not nearShop(player) then
		return
	end
	if profile.coins < rod.price then
		remote:FireClient(player, "Toast", "Moedas insuficientes. Venda mais peixes!")
		return
	end
	profile.coins -= rod.price
	profile.owned[rod.id] = true
	Inventory.place(profile, "rod:" .. rod.id)
	profile.held = "rod:" .. rod.id
	remote:FireClient(player, "Toast", `Você comprou: {rod.name}!`)
	applyHeld(player, profile)
end

function actions.Equip(player, profile, rodId)
	if type(rodId) ~= "string" or not Inventory.place(profile, "rod:" .. rodId) then
		return
	end
	profile.held = "rod:" .. rodId
	applyHeld(player, profile)
end

function actions.SellAll(player, profile)
	if profile.bagCount == 0 or not nearShop(player) then
		return
	end
	local earned = profile.bagValue
	profile.coins += earned
	profile.bagCount = 0
	profile.bagValue = 0
	profile.bag = {}
	Inventory.clean(profile) -- peixes vendidos saem dos slots e da mão
	remote:FireClient(player, "Sold", earned)
	applyHeld(player, profile)
end

-- Limite de pedidos por jogador: rajadas curtas passam, spam não.
local BURST, PER_SECOND = 20, 12
local budgets: { [Player]: { amount: number, at: number } } = {}

local function allowed(player: Player): boolean
	local now = os.clock()
	local budget = budgets[player] or { amount = BURST, at = now }
	budget.amount = math.min(BURST, budget.amount + (now - budget.at) * PER_SECOND)
	budget.at = now
	budgets[player] = budget
	if budget.amount < 1 then
		return false
	end
	budget.amount -= 1
	return true
end

remote.OnServerEvent:Connect(function(player, action, argument)
	local handler = type(action) == "string" and actions[action]
	local profile = PlayerData.get(player)
	if handler and profile and allowed(player) then
		handler(player, profile, argument)
	end
end)

shopPrompt.Triggered:Connect(function(player)
	remote:FireClient(player, "OpenShop")
end)

local function onCharacter(player: Player, character: Model)
	Fishing.cancel(player)
	character:WaitForChild("Humanoid", 10)
	character:WaitForChild("HumanoidRootPart", 10)
	task.wait() -- deixa o personagem terminar de entrar no mapa
	local profile = PlayerData.get(player)
	if profile and player.Character == character then
		Hands.set(player, profile.held)
	end
end

local function onPlayer(player: Player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local coins = Instance.new("IntValue")
	coins.Name = "Moedas"
	coins.Parent = stats
	stats.Parent = player

	local profile, loaded = PlayerData.load(player)
	if not profile then
		return
	end
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end
	sync(player)
	if not loaded then
		remote:FireClient(player, "Toast", "Não consegui carregar seu progresso. Nada será salvo agora; entre de novo mais tarde.")
	end
end

Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayer, player)
end
Players.PlayerRemoving:Connect(function(player)
	Fishing.forget(player)
	budgets[player] = nil
	PlayerData.release(player)
end)
PlayerData.start()
