-- Ponto de entrada do servidor: liga cenário, dados, pesca e loja.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Rods = require(Shared.Rods)
local World = require(script.World)
local PlayerData = require(script.PlayerData)
local Fishing = require(script.Fishing)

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

function actions.Cast(player, profile)
	Fishing.cast(player, profile.equipped, notifier(player))
end

function actions.Reel(player, profile)
	local catch = Fishing.reel(player, Rods.byId[profile.equipped].luck, notifier(player))
	if not catch then
		return
	end
	local isNew = not profile.found[catch.id]
	profile.found[catch.id] = true
	profile.bagCount += 1
	profile.bagValue += catch.value
	remote:FireClient(player, "Caught", catch, isNew)
	if catch.announce then
		remote:FireAllClients("Toast", `{catch.icon} {player.DisplayName} pescou {catch.name} ({catch.rarity})!`)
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
	profile.equipped = rod.id
	Fishing.cancel(player)
	remote:FireClient(player, "End")
	Fishing.giveRod(player, rod.id)
	remote:FireClient(player, "Toast", `Você comprou: {rod.name}!`)
	sync(player)
end

function actions.Equip(player, profile, rodId)
	if type(rodId) ~= "string" or not profile.owned[rodId] or profile.equipped == rodId or not nearShop(player) then
		return
	end
	profile.equipped = rodId
	Fishing.cancel(player)
	remote:FireClient(player, "End")
	Fishing.giveRod(player, rodId)
	sync(player)
end

function actions.SellAll(player, profile)
	if profile.bagCount == 0 or not nearShop(player) then
		return
	end
	local earned = profile.bagValue
	profile.coins += earned
	profile.bagCount = 0
	profile.bagValue = 0
	remote:FireClient(player, "Sold", earned)
	sync(player)
end

local lastAction: { [Player]: number } = {}

remote.OnServerEvent:Connect(function(player, action, argument)
	local handler = type(action) == "string" and actions[action]
	local profile = PlayerData.get(player)
	if not handler or not profile then
		return
	end
	local now = os.clock()
	if action ~= "Ready" and now - (lastAction[player] or 0) < 0.08 then
		return
	end
	lastAction[player] = now
	handler(player, profile, argument)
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
		Fishing.giveRod(player, profile.equipped)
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
	lastAction[player] = nil
	PlayerData.release(player)
end)
PlayerData.start()
