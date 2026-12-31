-- Constrói o cenário: terreno, lago, píer, árvores e a lojinha com o NPC.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Rods = require(Shared.Rods)
local RodModel = require(Shared.RodModel)
local FishingAreas = require(Shared.FishingAreas)

local World = {}

local WOOD = Color3.fromRGB(139, 94, 60)
local DARK_WOOD = Color3.fromRGB(92, 60, 38)

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function buildTerrain()
	local terrain = workspace.Terrain
	local c, r = Config.LAKE_CENTER, Config.LAKE_RADIUS
	terrain:FillBlock(CFrame.new(0, -12, 0), Vector3.new(512, 24, 512), Enum.Material.Grass)
	terrain:FillCylinder(CFrame.new(c.X, -10, c.Z), 20, r + 9, Enum.Material.Sand)
	terrain:FillCylinder(CFrame.new(c.X, -8, c.Z), 16, r, Enum.Material.Air)
	terrain:FillCylinder(CFrame.new(c.X, -8 + Config.WATER_Y / 2, c.Z), 16 + Config.WATER_Y, r, Enum.Material.Water)
	terrain.WaterColor = Color3.fromRGB(30, 130, 160)
	terrain.WaterTransparency = 0.5
	terrain.WaterWaveSize = 0.12

	local baseplate = workspace:FindFirstChild("Baseplate")
	if baseplate then
		baseplate:Destroy()
	end
end

-- Marca a água do lago como área de pesca. Para criar outro ponto de pesca, basta
-- pôr outro cilindro com a mesma etiqueta sobre a água.
local function buildFishingArea(map: Instance)
	local c, height = Config.LAKE_CENTER, 14
	local area = part(
		map,
		Vector3.new(height, Config.LAKE_RADIUS * 2, Config.LAKE_RADIUS * 2),
		CFrame.new(c.X, Config.WATER_Y - height / 2, c.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.new(),
		nil,
		Enum.PartType.Cylinder
	)
	area.Name = "AreaDePesca"
	area.Transparency = 1
	area.CanCollide = false
	area.CanTouch = false
	area.CanQuery = false
	area.CastShadow = false
	CollectionService:AddTag(area, FishingAreas.TAG)
end

local function buildBorders(map: Instance)
	for _, side in { { 254, 0, 2, 512 }, { -254, 0, 2, 512 }, { 0, 254, 512, 2 }, { 0, -254, 512, 2 } } do
		local wall = part(map, Vector3.new(side[3], 80, side[4]), CFrame.new(side[1], 40, side[2]), Color3.new())
		wall.Name = "Limite"
		wall.Transparency = 1
		wall.CanQuery = false
	end
end

local function buildDock(map: Instance)
	for z = -22, -62, -2 do
		part(map, Vector3.new(8, 0.6, 1.8), CFrame.new(0, 0.7, z), if z % 4 == 0 then WOOD else DARK_WOOD, Enum.Material.WoodPlanks)
	end
	for z = -26, -62, -12 do
		for _, x in { -4, 4 } do
			part(map, Vector3.new(0.9, 18, 0.9), CFrame.new(x, -6, z), DARK_WOOD, Enum.Material.Wood)
		end
	end
end

local function buildTrees(map: Instance)
	local rng = Random.new(7)
	local placed = 0
	while placed < 60 do
		local x, z = rng:NextNumber(-235, 235), rng:NextNumber(-235, 235)
		local fromLake = (Vector3.new(x, 0, z) - Config.LAKE_CENTER).Magnitude
		if fromLake > Config.LAKE_RADIUS + 18 and Vector2.new(x, z).Magnitude > 60 then
			placed += 1
			local h = rng:NextNumber(9, 15)
			part(map, Vector3.new(1.8, h, 1.8), CFrame.new(x, h / 2, z), DARK_WOOD, Enum.Material.Wood)
			local green = Color3.fromRGB(rng:NextInteger(45, 85), rng:NextInteger(125, 165), rng:NextInteger(50, 75))
			for i = 1, 3 do
				local s = rng:NextNumber(7, 10)
				local offset = Vector3.new(rng:NextNumber(-2, 2), h + (i - 2) * 2.5, rng:NextNumber(-2, 2))
				local leaf = part(map, Vector3.new(s, s, s), CFrame.new(Vector3.new(x, 0, z) + offset), green, Enum.Material.Grass, Enum.PartType.Ball)
				leaf.CanCollide = false
			end
		end
	end
end

local function buildNpc(parent: Instance, at: CFrame)
	local npc = Instance.new("Model")
	npc.Name = "Seu Tião"
	local skin = Color3.fromRGB(176, 120, 84)
	local shirt = Color3.fromRGB(215, 70, 55)
	local jeans = Color3.fromRGB(50, 75, 120)
	local straw = Color3.fromRGB(228, 196, 110)

	part(npc, Vector3.new(0.95, 2, 1), at * CFrame.new(-0.5, 1, 0), jeans)
	part(npc, Vector3.new(0.95, 2, 1), at * CFrame.new(0.5, 1, 0), jeans)
	local torso = part(npc, Vector3.new(2, 2, 1), at * CFrame.new(0, 3, 0), shirt, Enum.Material.Fabric)
	part(npc, Vector3.new(0.95, 2, 1), at * CFrame.new(-1.5, 3, 0), skin)
	-- braço direito acenando
	part(npc, Vector3.new(0.95, 2, 1), at * CFrame.new(1.6, 4.1, 0) * CFrame.Angles(0, 0, math.rad(-160)), skin)
	part(npc, Vector3.new(1.3, 1.3, 1.3), at * CFrame.new(0, 4.65, 0), skin)
	for _, x in { -0.27, 0.27 } do
		part(npc, Vector3.new(0.17, 0.28, 0.1), at * CFrame.new(x, 4.8, -0.64), Color3.fromRGB(25, 25, 25))
	end
	part(npc, Vector3.new(0.85, 0.2, 0.15), at * CFrame.new(0, 4.45, -0.67), Color3.fromRGB(235, 235, 235)) -- bigode
	part(npc, Vector3.new(0.18, 3, 3), at * CFrame.new(0, 5.35, 0) * CFrame.Angles(0, 0, math.rad(90)), straw, Enum.Material.Fabric, Enum.PartType.Cylinder)
	part(npc, Vector3.new(0.8, 1.5, 1.5), at * CFrame.new(0, 5.75, 0) * CFrame.Angles(0, 0, math.rad(90)), straw, Enum.Material.Fabric, Enum.PartType.Cylinder)
	npc.PrimaryPart = torso
	npc.Parent = parent

	local tag = Instance.new("BillboardGui")
	tag.Size = UDim2.fromScale(7, 1.4)
	tag.StudsOffset = Vector3.new(0, 4.2, 0)
	tag.MaxDistance = 90
	tag.Adornee = torso
	tag.Parent = torso
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = "Seu Tião"
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Parent = tag
end

local function buildShop(map: Instance): ProximityPrompt
	local shop = Instance.new("Model")
	shop.Name = "Lojinha"
	shop.Parent = map
	local pos = Config.SHOP_POSITION
	local at = CFrame.lookAt(pos, Vector3.new(0, 0, pos.Z)) -- frente virada para o ponto de nascimento

	part(shop, Vector3.new(24, 0.4, 14), at * CFrame.new(0, 0.2, 0), WOOD, Enum.Material.WoodPlanks)
	part(shop, Vector3.new(24, 10, 0.6), at * CFrame.new(0, 5.4, 5.5), DARK_WOOD, Enum.Material.WoodPlanks)
	for _, x in { -11.5, 11.5 } do
		part(shop, Vector3.new(0.8, 10, 0.8), at * CFrame.new(x, 5.4, -5.5), DARK_WOOD, Enum.Material.Wood)
	end
	for i = 0, 7 do -- toldo listrado
		local color = if i % 2 == 0 then Color3.fromRGB(225, 70, 60) else Color3.fromRGB(245, 240, 230)
		part(shop, Vector3.new(3.25, 0.4, 15), at * CFrame.new(-11.375 + i * 3.25, 10.7, 0) * CFrame.Angles(math.rad(5), 0, 0), color, Enum.Material.Fabric)
	end
	local counter = part(shop, Vector3.new(15, 3, 1.8), at * CFrame.new(0, 1.9, -3.5), WOOD, Enum.Material.WoodPlanks)

	local sign = part(shop, Vector3.new(15, 2.6, 0.4), at * CFrame.new(0, 12.6, -6.5), Color3.fromRGB(35, 65, 90), Enum.Material.Wood)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = sign
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Text = "LOJINHA DO TIÃO"
	text.TextScaled = true
	text.Font = Enum.Font.GothamBold
	text.TextColor3 = Color3.fromRGB(255, 225, 120)
	text.Parent = gui

	for i, rod in Rods.list do -- as 12 varas penduradas na parede
		local x = 10.45 - (i - 1) * 1.9
		RodModel.display(rod, at * CFrame.new(x, 1.9, 4.8) * CFrame.Angles(math.rad(90), 0, 0), shop)
	end

	buildNpc(shop, at * CFrame.new(0, 0.4, -0.8))

	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = "Seu Tião"
	prompt.ActionText = "Ver varas"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 13
	prompt.RequiresLineOfSight = false
	prompt.Parent = counter
	return prompt
end

function World.build(): ProximityPrompt
	Lighting.ClockTime = 16.5
	Lighting.Brightness = 2.5
	Lighting.OutdoorAmbient = Color3.fromRGB(135, 125, 125)
	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Density = 0.28
	atmosphere.Color = Color3.fromRGB(255, 220, 190)
	atmosphere.Parent = Lighting

	buildTerrain()
	local map = Instance.new("Folder")
	map.Name = "Mapa"
	map.Parent = workspace
	buildFishingArea(map)
	buildBorders(map)
	buildDock(map)
	buildTrees(map)
	return buildShop(map)
end

return World
