-- CrowdRenderer: população VISUAL, separada da população simulada.
-- Desenha poucos bonecos low-poly (1 a cada N moradores, com teto por plataforma) andando
-- pelas estradas. Objetos são reutilizados (pool) e movidos em lote (BulkMoveTo) a ~12 Hz,
-- em um único laço — nunca um script ou loop por habitante.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local GridMath = require(Shared:WaitForChild("Sim"):WaitForChild("GridMath"))

local CrowdRenderer = {}

local CROWD = Config.Client.Crowd
local GRID = Config.Game.GridSize
local CELL = Config.Game.CellSize
local TOP = Config.Game.GroundTop

local SHIRTS = {
	Color3.fromRGB(230, 90, 80),
	Color3.fromRGB(80, 140, 230),
	Color3.fromRGB(250, 200, 70),
	Color3.fromRGB(120, 200, 120),
	Color3.fromRGB(190, 120, 220),
	Color3.fromRGB(240, 240, 240),
}
local SKINS = {
	Color3.fromRGB(255, 220, 185),
	Color3.fromRGB(225, 175, 130),
	Color3.fromRGB(160, 110, 75),
	Color3.fromRGB(100, 70, 50),
}

function CrowdRenderer:Init(app)
	self.App = app
	self.Agents = {}
	self.Pool = {}
	self.Rng = Random.new()
	local mobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	self.MaxVisible = mobile and CROWD.MaxVisualMobile or CROWD.MaxVisualDesktop
end

local function makePart(size, color)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Size = size
	p.Color = color
	return p
end

function CrowdRenderer:Start()
	local folder = Instance.new("Folder")
	folder.Name = "VisualCrowd"
	folder.Parent = workspace
	self.Folder = folder

	local interval = 1 / CROWD.UpdateHz
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < interval then
			return
		end
		local step = acc
		acc = 0
		self:_syncCount()
		self:_step(step)
	end)
end

function CrowdRenderer:_targetCount()
	local stats = self.App.Mirror.Stats
	if not stats or #self.App.Mirror:GetRoadList() == 0 then
		return 0
	end
	return math.min(self.MaxVisible, math.floor((stats.Population or 0) / CROWD.ResidentsPerVisual))
end

function CrowdRenderer:_acquire()
	local agent = table.remove(self.Pool)
	if not agent then
		agent = {
			Body = makePart(Vector3.new(1.4, 2.2, 0.9), SHIRTS[self.Rng:NextInteger(1, #SHIRTS)]),
			Head = makePart(Vector3.new(1, 1, 1), SKINS[self.Rng:NextInteger(1, #SKINS)]),
		}
	end
	local roads = self.App.Mirror:GetRoadList()
	agent.From = roads[self.Rng:NextInteger(1, #roads)]
	agent.To = agent.From
	agent.T = 1
	agent.Side = self.Rng:NextNumber() < 0.5 and -2.6 or 2.6
	agent.Speed = CROWD.WalkSpeed * self.Rng:NextNumber(0.8, 1.2)
	agent.Body.Parent = self.Folder
	agent.Head.Parent = self.Folder
	return agent
end

function CrowdRenderer:_release(agent)
	agent.Body.Parent = nil
	agent.Head.Parent = nil
	table.insert(self.Pool, agent)
end

function CrowdRenderer:_syncCount()
	local target = self:_targetCount()
	while #self.Agents < target do
		table.insert(self.Agents, self:_acquire())
	end
	while #self.Agents > target do
		self:_release(table.remove(self.Agents))
	end
end

function CrowdRenderer:_nextCell(agent)
	local mirror = self.App.Mirror
	local x, z = GridMath.Coords(GRID, agent.To)
	local options = {}
	for _, n in ipairs(GridMath.Neighbors) do
		local nx, nz = x + n[1], z + n[2]
		if GridMath.InBounds(GRID, nx, nz) then
			local index = GridMath.Index(GRID, nx, nz)
			if mirror:IsRoad(index) and index ~= agent.From then
				table.insert(options, index)
			end
		end
	end
	if #options == 0 then
		return agent.From -- beco sem saída: volta
	end
	return options[self.Rng:NextInteger(1, #options)]
end

function CrowdRenderer:_step(dt)
	local n = #self.Agents
	if n == 0 then
		return
	end
	local mirror = self.App.Mirror
	local parts = table.create(n * 2)
	local frames = table.create(n * 2)
	for _, agent in ipairs(self.Agents) do
		-- estrada removida sob o boneco: reposiciona
		if not mirror:IsRoad(agent.To) or not mirror:IsRoad(agent.From) then
			local roads = mirror:GetRoadList()
			if #roads > 0 then
				agent.From = roads[self.Rng:NextInteger(1, #roads)]
				agent.To = agent.From
				agent.T = 1
			end
		end
		agent.T += agent.Speed * dt / CELL
		if agent.T >= 1 then
			local nextCell = self:_nextCell(agent)
			agent.From = agent.To
			agent.To = nextCell
			agent.T = 0
		end
		local ax, az = GridMath.CellCenter(Config.Game, GridMath.Coords(GRID, agent.From))
		local bx, bz = GridMath.CellCenter(Config.Game, GridMath.Coords(GRID, agent.To))
		local dir = Vector3.new(bx - ax, 0, bz - az)
		if dir.Magnitude < 1e-3 then
			dir = Vector3.new(0, 0, 1)
		else
			dir = dir.Unit
		end
		local side = Vector3.new(-dir.Z, 0, dir.X) * agent.Side
		local pos = Vector3.new(ax + (bx - ax) * agent.T, TOP, az + (bz - az) * agent.T) + side
		local look = CFrame.lookAt(pos, pos + dir)
		table.insert(parts, agent.Body)
		table.insert(frames, look + Vector3.new(0, 1.3, 0))
		table.insert(parts, agent.Head)
		table.insert(frames, look + Vector3.new(0, 2.95, 0))
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

return CrowdRenderer
