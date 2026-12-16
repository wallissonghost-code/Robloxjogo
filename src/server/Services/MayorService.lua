-- MayorService: define o prefeito (primeiro jogador do servidor) e quem é desenvolvedor.
-- A cidade pertence ao prefeito; ao trocar de prefeito, a cidade é salva e a do novo é carregada.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local MayorService = {
	Name = "MayorService",
	Implemented = true,
}

function MayorService:Init(registry)
	self.R = registry
	self.Mayor = nil
end

function MayorService:Start()
	Players.PlayerAdded:Connect(function(player)
		self:_onAdded(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		self:_onRemoving(player)
	end)
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(self._onAdded, self, player)
	end
end

function MayorService:IsDeveloper(player)
	if RunService:IsStudio() then
		return true
	end
	if game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId then
		return true
	end
	return table.find(Config.LiveEvents.DeveloperUserIds, player.UserId) ~= nil
end

function MayorService:IsMayor(player)
	return self.Mayor == player
end

function MayorService:CanBuild(player)
	return self.Mayor == player or Config.Game.SpectatorsCanBuild
end

function MayorService:GetMayor()
	return self.Mayor
end

function MayorService:_onAdded(player)
	player:SetAttribute("IsDeveloper", self:IsDeveloper(player))
	if not self.Mayor then
		self:_assign(player, false)
	else
		player:SetAttribute("IsMayor", false)
	end
end

function MayorService:_assign(player, reset)
	self.Mayor = player
	player:SetAttribute("IsMayor", true)
	local R = self.R
	if reset then
		R.SimulationService:NewCity()
	end
	R.EventService:Log(player.DisplayName .. " assumiu a prefeitura.", "info")
	task.spawn(function()
		R.PersistenceService:LoadFor(player)
	end)
end

function MayorService:_onRemoving(player)
	if player ~= self.Mayor then
		return
	end
	local R = self.R
	R.PersistenceService:SaveFor(player)
	self.Mayor = nil
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= player then
			self:_assign(other, true)
			R.SimulationService:BroadcastReset()
			break
		end
	end
end

return MayorService
