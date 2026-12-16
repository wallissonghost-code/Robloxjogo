-- Modelos low-poly procedurais (poucas peças, sem malhas externas).
-- Usado pelo servidor (construções reais) e pelo cliente (pré-visualização).
-- O modelo é montado centrado na origem, sem rotação; o chamador usa PivotTo.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local GridMath = require(Shared:WaitForChild("Sim"):WaitForChild("GridMath"))

local BuildingModels = {}

local CELL = Config.Game.CellSize

local function rgb(t)
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function shade(color, k)
	return Color3.new(math.clamp(color.R * k, 0, 1), math.clamp(color.G * k, 0, 1), math.clamp(color.B * k, 0, 1))
end

local function part(model, className, size, cframe, color, opts)
	local p = Instance.new(className)
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = (opts and opts.Material) or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CastShadow = not (opts and opts.NoShadow)
	if opts and opts.Shape then
		p.Shape = opts.Shape
	end
	if opts and opts.Name then
		p.Name = opts.Name
	end
	p.Parent = model
	return p
end

-- Cilindro em pé (o eixo do cilindro no Roblox é X).
local function cylinder(model, diameter, height, pos, color)
	return part(model, "Part", Vector3.new(height, diameter, diameter), CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)), color, { Shape = Enum.PartType.Cylinder })
end

-- Telhado de duas águas: duas cunhas com as faces altas encostadas no centro.
local function gableRoof(model, width, depth, height, baseY, color)
	part(model, "WedgePart", Vector3.new(width, height, depth / 2), CFrame.new(0, baseY + height / 2, -depth / 4), color)
	part(model, "WedgePart", Vector3.new(width, height, depth / 2), CFrame.new(0, baseY + height / 2, depth / 4) * CFrame.Angles(0, math.rad(180), 0), color)
end

local VARIANTS = {
	House = { { 120, 190, 110 }, { 236, 200, 150 }, { 200, 120, 110 }, { 150, 180, 220 }, { 240, 230, 200 } },
	Commerce = { { 90, 150, 220 }, { 160, 110, 210 }, { 80, 190, 170 } },
}

local function variantColor(typeId, def, seed)
	local list = VARIANTS[typeId]
	if not list or not seed then
		return rgb(def.Color)
	end
	return rgb(list[(seed % #list) + 1])
end

local builders = {}

function builders.House(model, def, level, w, d, color)
	local floorH = 6
	local h = floorH * (1 + (level - 1) * 0.8)
	part(model, "Part", Vector3.new(w - 4, h, d - 6), CFrame.new(0, h / 2, 0), color)
	gableRoof(model, w - 3, d - 4, 4, h, Color3.fromRGB(150, 70, 55))
	part(model, "Part", Vector3.new(2, 3.5, 0.4), CFrame.new(0, 1.75, -(d - 6) / 2 - 0.2), Color3.fromRGB(90, 60, 40), { NoShadow = true })
	return h + 4
end

function builders.Commerce(model, def, level, w, d, color)
	local h = 8 + (level - 1) * 5
	part(model, "Part", Vector3.new(w - 3, h, d - 4), CFrame.new(0, h / 2, 0), color)
	part(model, "Part", Vector3.new(w - 2, 0.6, d - 3), CFrame.new(0, h + 0.3, 0), shade(color, 0.7))
	part(model, "Part", Vector3.new(w - 3, 0.4, 2.5), CFrame.new(0, 4, -(d - 4) / 2 - 1.25), Color3.fromRGB(240, 80, 70), { NoShadow = true })
	part(model, "Part", Vector3.new(w - 6, 3, 0.3), CFrame.new(0, 1.5, -(d - 4) / 2 - 0.15), Color3.fromRGB(200, 235, 255), { Material = Enum.Material.Glass, NoShadow = true })
	return h + 1
end

function builders.Industry(model, def, level, w, d, color)
	local h = 8 + (level - 1) * 3
	part(model, "Part", Vector3.new(w - 4, h, d - 8), CFrame.new(0, h / 2, -2), color)
	part(model, "WedgePart", Vector3.new(w - 4, 3, (d - 8) / 2), CFrame.new(0, h + 1.5, -2 - (d - 8) / 4), shade(color, 0.75))
	part(model, "WedgePart", Vector3.new(w - 4, 3, (d - 8) / 2), CFrame.new(0, h + 1.5, -2 + (d - 8) / 4), shade(color, 0.75))
	local stackH = h + 10
	cylinder(model, 3, stackH, Vector3.new(w / 2 - 5, stackH / 2, d / 2 - 5), Color3.fromRGB(120, 110, 105))
	cylinder(model, 3.4, 1, Vector3.new(w / 2 - 5, stackH, d / 2 - 5), Color3.fromRGB(60, 55, 55))
	part(model, "Part", Vector3.new(6, 3, 5), CFrame.new(-(w / 2 - 6), 1.5, d / 2 - 4), Color3.fromRGB(110, 120, 130))
	return stackH
end

function builders.PowerPlant(model, def, level, w, d, color)
	local h = 7 + (level - 1) * 2
	part(model, "Part", Vector3.new(w - 6, h, 10), CFrame.new(0, h / 2, -(d / 2 - 8)), color)
	local towerH = 16 + (level - 1) * 4
	for _, x in ipairs({ -7, 7 }) do
		cylinder(model, 10, towerH, Vector3.new(x, towerH / 2, 5), Color3.fromRGB(215, 215, 210))
		cylinder(model, 10.4, 1, Vector3.new(x, towerH, 5), Color3.fromRGB(150, 150, 150))
	end
	part(model, "Part", Vector3.new(4, 4, 0.4), CFrame.new(0, h - 2, -(d / 2 - 8) - 5.2), Color3.fromRGB(255, 220, 40), { Material = Enum.Material.Neon, NoShadow = true })
	return towerH
end

function builders.WaterTower(model, def, level, w, d, color)
	local legH = 10 + (level - 1) * 3
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			part(model, "Part", Vector3.new(1.2, legH, 1.2), CFrame.new(sx * 5, legH / 2, sz * 5), Color3.fromRGB(110, 115, 125))
		end
	end
	local tankH = 7
	cylinder(model, 14, tankH, Vector3.new(0, legH + tankH / 2, 0), color)
	part(model, "Part", Vector3.new(10, 1.5, 10), CFrame.new(0, legH + tankH + 0.75, 0), shade(color, 0.75))
	part(model, "Part", Vector3.new(5, 4, 4), CFrame.new(w / 2 - 4, 2, -(d / 2 - 3)), Color3.fromRGB(200, 205, 210))
	return legH + tankH + 1.5
end

function builders.CityHall(model, def, level, w, d, color)
	part(model, "Part", Vector3.new(w - 2, 1.5, d - 2), CFrame.new(0, 0.75, 0), Color3.fromRGB(200, 195, 185))
	local h = 11
	part(model, "Part", Vector3.new(w - 8, h, d - 12), CFrame.new(0, 1.5 + h / 2, 2), color)
	for _, x in ipairs({ -9, -3, 3, 9 }) do
		cylinder(model, 1.6, h, Vector3.new(x, 1.5 + h / 2, -(d - 12) / 2 - 1), Color3.fromRGB(250, 248, 240))
	end
	local roofY = 1.5 + h
	part(model, "Part", Vector3.new(w - 6, 1, d - 8), CFrame.new(0, roofY + 0.5, 0), shade(color, 0.85))
	part(model, "Part", Vector3.new(10, 10, 10), CFrame.new(0, roofY + 3, 2), Color3.fromRGB(90, 140, 120), { Shape = Enum.PartType.Ball })
	part(model, "Part", Vector3.new(0.4, 8, 0.4), CFrame.new(0, roofY + 11, 2), Color3.fromRGB(80, 80, 80))
	part(model, "Part", Vector3.new(0.2, 2, 3), CFrame.new(0, roofY + 14, 3.5), Color3.fromRGB(40, 160, 80), { NoShadow = true })
	return roofY + 15
end

-- Cria o modelo de uma construção.
-- opts.Ghost = true cria pré-visualização (transparente, sem colisão, sem consultas).
-- opts.Seed (número) escolhe uma variação de cor estável.
function BuildingModels.Create(typeId, level, opts)
	local def = Config.Buildings.Types[typeId]
	assert(def, "Tipo de construção desconhecido: " .. tostring(typeId))
	level = level or 1
	local model = Instance.new("Model")
	model.Name = typeId

	local w, d = def.Size[1] * CELL, def.Size[2] * CELL
	local root = part(model, "Part", Vector3.new(w - 0.4, 0.3, d - 0.4), CFrame.new(0, 0.15, 0), Color3.fromRGB(165, 170, 160), { Name = "Root", NoShadow = true })
	root.PivotOffset = CFrame.new(0, -0.15, 0) -- pivô no nível do chão
	model.PrimaryPart = root

	local height = 6
	local builder = builders[typeId]
	if builder then
		height = builder(model, def, level, w, d, variantColor(typeId, def, opts and opts.Seed))
	end
	model:SetAttribute("Height", height)

	if opts and opts.Ghost then
		for _, p in ipairs(model:GetDescendants()) do
			if p:IsA("BasePart") then
				p.Transparency = p == root and 1 or 0.5
				p.CanCollide = false
				p.CanQuery = false
				p.CanTouch = false
				p.CastShadow = false
			end
		end
	end
	return model
end

-- CFrame final de uma construção dada a origem (canto) e rotação na grade.
function BuildingModels.PlacementCFrame(typeId, cx, cz, rot)
	local def = Config.Buildings.Types[typeId]
	local wx, wz = GridMath.FootprintCenter(Config.Game, def.Size, cx, cz, rot)
	return CFrame.new(wx, Config.Game.GroundTop, wz) * CFrame.Angles(0, rot * math.pi / 2, 0)
end

return BuildingModels
