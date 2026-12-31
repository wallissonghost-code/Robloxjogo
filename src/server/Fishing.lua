-- Pesca: o servidor decide tudo (quando fisga, se deu tempo e o que saiu).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Rods = require(Shared.Rods)
local RodModel = require(Shared.RodModel)
local Catches = require(Shared.Catches)

local Fishing = {}

type Session = { bobber: BasePart, origin: Vector3, biteAt: number? }

local sessions: { [Player]: Session } = {}
local nextCast: { [Player]: number } = {}
local rng = Random.new()

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function aliveRoot(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return root
	end
	return nil
end

-- Coloca a vara equipada na mão do personagem.
function Fishing.giveRod(player: Player, rodId: string)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid then
		return
	end
	for _, place in { character, player:FindFirstChildOfClass("Backpack") } :: { Instance } do
		for _, child in place:GetChildren() do
			if child:IsA("Tool") and child:GetAttribute("RodId") then
				child:Destroy()
			end
		end
	end
	local rod = Rods.byId[rodId]
	local tool = Instance.new("Tool")
	tool.Name = rod.name
	tool.CanBeDropped = false
	tool.ManualActivationOnly = true
	tool.Grip = CFrame.Angles(math.rad(-40), 0, 0) -- inclina a ponta para cima
	tool:SetAttribute("RodId", rodId)
	RodModel.build(rod, tool)
	tool.Parent = character
end

local function bobberSpot(root: BasePart): Vector3
	local center, limit = Config.LAKE_CENTER, Config.LAKE_RADIUS - 6
	local look = flat(root.CFrame.LookVector)
	look = if look.Magnitude > 0.05 then look.Unit else Vector3.new(0, 0, -1)
	local offset = flat(root.Position) + look * 20 - center
	if offset.Magnitude > limit then
		offset = offset.Unit * limit
	end
	local spot = center + offset
	if math.abs(spot.X) < 5.5 and spot.Z > -64 then -- não cai em cima do píer
		spot = Vector3.new(if spot.X < 0 then -7 else 7, 0, spot.Z)
	end
	return Vector3.new(spot.X, Config.WATER_Y + 0.2, spot.Z)
end

local function createBobber(player: Player, position: Vector3): BasePart
	local bobber = Instance.new("Part")
	bobber.Name = "Boia"
	bobber.Shape = Enum.PartType.Ball
	bobber.Size = Vector3.new(1.1, 1.1, 1.1)
	bobber.Color = Color3.fromRGB(235, 55, 50)
	bobber.Anchored = true
	bobber.CanCollide = false
	bobber.CanTouch = false
	bobber.CanQuery = false
	bobber.Position = position
	local hook = Instance.new("Attachment")
	hook.Parent = bobber

	local tool = player.Character and player.Character:FindFirstChildOfClass("Tool")
	local handle = tool and tool:FindFirstChild("Handle")
	local tip = handle and handle:FindFirstChild("PontaDaVara")
	if tip and tip:IsA("Attachment") then
		local line = Instance.new("Beam")
		line.Attachment0 = tip
		line.Attachment1 = hook
		line.Width0 = 0.06
		line.Width1 = 0.06
		line.CurveSize0 = 0
		line.CurveSize1 = 0
		line.FaceCamera = true
		line.Color = ColorSequence.new(Color3.new(1, 1, 1))
		line.Transparency = NumberSequence.new(0.2)
		line.Parent = bobber
	end
	bobber.Parent = workspace
	return bobber
end

local function finish(player: Player)
	local session = sessions[player]
	if session then
		sessions[player] = nil
		session.bobber:Destroy()
		nextCast[player] = os.clock() + 0.5
	end
end

function Fishing.cancel(player: Player)
	finish(player)
end

function Fishing.forget(player: Player)
	finish(player)
	nextCast[player] = nil
end

-- notify(evento, dados) manda uma mensagem para o cliente desse jogador.
function Fishing.cast(player: Player, rodId: string, notify: (string, any?) -> ())
	if sessions[player] or os.clock() < (nextCast[player] or 0) then
		return
	end
	local root = aliveRoot(player)
	if not root then
		return
	end
	if flat(root.Position - Config.LAKE_CENTER).Magnitude > Config.LAKE_RADIUS + Config.SHORE_RANGE then
		notify("Toast", "Chegue mais perto do lago para pescar!")
		return
	end
	if root.Position.Y < 0 then
		notify("Toast", "Saia da água para pescar!")
		return
	end

	local character = player.Character :: Model
	local tool = character:FindFirstChildOfClass("Tool")
	if not tool or tool:GetAttribute("RodId") ~= rodId then
		Fishing.giveRod(player, rodId)
	end

	local session: Session = { bobber = createBobber(player, bobberSpot(root)), origin = root.Position }
	sessions[player] = session
	notify("Cast")

	task.spawn(function()
		local biteTime = os.clock() + rng:NextNumber(Config.BITE_MIN, Config.BITE_MAX)
		local endTime = math.huge
		while sessions[player] == session do
			local now = os.clock()
			local current = aliveRoot(player)
			if not current or (current.Position - session.origin).Magnitude > Config.MAX_WALK_WHILE_FISHING then
				finish(player)
				notify("End", "Você se afastou e a linha voltou.")
				return
			elseif not session.biteAt and now >= biteTime then
				session.biteAt = now
				endTime = now + Config.REEL_WINDOW + Config.LATENCY_GRACE
				session.bobber.Position -= Vector3.new(0, 0.9, 0)
				notify("Bite")
			elseif now >= endTime then
				finish(player)
				notify("End", "Escapou! Puxe mais rápido.")
				return
			end
			task.wait(0.1)
		end
	end)
end

-- Devolve o que foi pescado, ou nil se puxou cedo demais.
function Fishing.reel(player: Player, luck: number, notify: (string, any?) -> ()): any?
	local session = sessions[player]
	if not session then
		notify("End") -- destrava o botão se o cliente ficou fora de sincronia
		return nil
	end
	local hooked = session.biteAt ~= nil
	finish(player)
	if not hooked then
		notify("End", "Puxou cedo demais! Espere fisgar.")
		return nil
	end
	return Catches.roll(luck, function()
		return rng:NextNumber() * (1 - 1e-9)
	end)
end

return Fishing
