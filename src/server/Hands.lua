-- Coloca na mão do personagem o item equipado (ou esvazia a mão).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rods = require(Shared.Rods)
local Items = require(Shared.Items)
local RodModel = require(Shared.RodModel)
local CatchModel = require(Shared.CatchModel)

local Hands = {}

local ATTRIBUTE = "ItemKey"

function Hands.isHolding(player: Player, key: string): boolean
	local tool = player.Character and player.Character:FindFirstChildOfClass("Tool")
	return tool ~= nil and tool:GetAttribute(ATTRIBUTE) == key
end

function Hands.set(player: Player, key: string?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or (key and Hands.isHolding(player, key)) then
		return
	end
	for _, place in { character, player:FindFirstChildOfClass("Backpack") } :: { Instance } do
		for _, child in place:GetChildren() do
			if child:IsA("Tool") and child:GetAttribute(ATTRIBUTE) then
				child:Destroy()
			end
		end
	end
	local item = Items.get(key)
	if not item or humanoid.Health <= 0 then
		return
	end
	local tool = Instance.new("Tool")
	tool.Name = item.name
	tool.CanBeDropped = false
	tool.ManualActivationOnly = true
	tool:SetAttribute(ATTRIBUTE, item.key)
	if item.kind == "rod" then
		tool.Grip = CFrame.Angles(math.rad(-40), 0, 0) -- inclina a ponta para cima
		RodModel.build(Rods.byId[item.id], tool)
	else
		CatchModel.build(item.id, tool)
	end
	tool.Parent = character
end

return Hands
