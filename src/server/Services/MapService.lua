-- MapService: terreno plano low-poly, limites do mapa, iluminação e pastas da cidade.
-- Sem decorações: o mapa começa vazio para o prefeito construir.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local MapService = {
	Name = "MapService",
	Implemented = true,
}

function MapService:Init(registry)
	self.R = registry
end

local function ensureFolder(parent, name)
	local folder = parent:FindFirstChild(name)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = name
		folder.Parent = parent
	end
	return folder
end

function MapService:Start()
	local size = Config.Game.MapSize
	local top = Config.Game.GroundTop

	local ground = workspace:FindFirstChild("Ground")
	if not ground then
		ground = Instance.new("Part")
		ground.Name = "Ground"
		ground.Parent = workspace
	end
	ground.Anchored = true
	ground.Size = Vector3.new(size, 4, size)
	ground.CFrame = CFrame.new(0, top - 2, 0)
	ground.Color = Color3.fromRGB(106, 168, 79)
	ground.Material = Enum.Material.SmoothPlastic
	ground.TopSurface = Enum.SurfaceType.Smooth
	ground.CastShadow = false

	-- Paredes invisíveis para personagens em terceira pessoa não caírem do mapa.
	local bounds = ensureFolder(workspace, "MapBounds")
	bounds:ClearAllChildren()
	local half = size / 2
	local wallH = 60
	local walls = {
		{ Vector3.new(size, wallH, 2), Vector3.new(0, top + wallH / 2, -half - 1) },
		{ Vector3.new(size, wallH, 2), Vector3.new(0, top + wallH / 2, half + 1) },
		{ Vector3.new(2, wallH, size), Vector3.new(-half - 1, top + wallH / 2, 0) },
		{ Vector3.new(2, wallH, size), Vector3.new(half + 1, top + wallH / 2, 0) },
	}
	for i, w in ipairs(walls) do
		local wall = Instance.new("Part")
		wall.Name = "Wall" .. i
		wall.Anchored = true
		wall.Transparency = 1
		wall.CanQuery = false
		wall.CastShadow = false
		wall.Size = w[1]
		wall.CFrame = CFrame.new(w[2])
		wall.Parent = bounds
	end

	-- Ponto de nascimento discreto ao lado da prefeitura, sobre a estrada de acesso.
	local spawn = workspace:FindFirstChildOfClass("SpawnLocation")
	if spawn then
		spawn.Transparency = 1
		spawn.CanCollide = false
		spawn.CastShadow = false
		for _, child in ipairs(spawn:GetChildren()) do
			if child:IsA("Decal") then
				child:Destroy()
			end
		end
	end

	local city = ensureFolder(workspace, "City")
	self.CityFolder = city
	self.BuildingsFolder = ensureFolder(city, "Buildings")
	self.RoadsFolder = ensureFolder(city, "Roads")

	-- Iluminação clara e uniforme (boa leitura em transmissões). O cliente anima o horário.
	Lighting.Ambient = Color3.fromRGB(110, 110, 120)
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 150, 160)
	Lighting.Brightness = 2.2
	Lighting.GlobalShadows = true
	Lighting.FogEnd = 4000
	Lighting.FogColor = Color3.fromRGB(190, 215, 235)
end

return MapService
