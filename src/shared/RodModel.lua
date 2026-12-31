-- Monta a vara em peças. Usado na mão do jogador, na parede da loja e no menu.
-- A vara aponta para -Z a partir do cabo (Handle), que fica na origem.
local RodModel = {}

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

function RodModel.build(rod: any, parent: Instance): (BasePart, Attachment)
	local color, accent = rgb(rod.color), rgb(rod.accent)
	local sideways = CFrame.Angles(0, math.rad(90), 0) -- cilindros são deitados no eixo X

	local function piece(name: string, length: number, width: number, cf: CFrame, tint: Color3, material: any): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(length, width, width)
		p.CFrame = cf
		p.Color = tint
		p.Material = material
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = parent
		return p
	end

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.3, 0.3, 1.6)
	handle.CFrame = CFrame.identity
	handle.Color = accent
	handle.Material = Enum.Material.SmoothPlastic
	handle.CanCollide = false
	handle.CanQuery = false
	handle.CanTouch = false
	handle.Massless = true
	handle.Parent = parent

	local material = (Enum.Material :: any)[rod.material]
	local pieces = {
		piece("Base", 3, 0.22, CFrame.new(0, 0, -2.3) * sideways, color, material),
		piece("Ponta", 3, 0.13, CFrame.new(0, 0, -5.3) * sideways, color, material),
		piece("Anel1", 0.15, 0.36, CFrame.new(0, 0, -1.4) * sideways, accent, Enum.Material.Metal),
		piece("Anel2", 0.15, 0.3, CFrame.new(0, 0, -3.8) * sideways, accent, Enum.Material.Metal),
		piece("Carretilha", 0.35, 0.8, CFrame.new(0, -0.5, -0.7), accent, Enum.Material.Metal),
	}
	for _, p in pieces do
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = handle
		weld.Part1 = p
		weld.Parent = p
	end

	local tip = Instance.new("Attachment")
	tip.Name = "PontaDaVara"
	tip.Position = Vector3.new(0, 0, -6.8)
	tip.Parent = handle

	if rod.glow then
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = 9
		light.Brightness = 1.2
		light.Parent = pieces[2]
	end
	if rod.effect == "spark" then
		local spark = Instance.new("ParticleEmitter")
		spark.Color = ColorSequence.new(color, accent)
		spark.LightEmission = 0.8
		spark.Size = NumberSequence.new(0.25, 0)
		spark.Lifetime = NumberRange.new(0.4, 0.9)
		spark.Rate = 14
		spark.Speed = NumberRange.new(0.5, 1.5)
		spark.SpreadAngle = Vector2.new(180, 180)
		spark.Parent = pieces[2]
	end
	return handle, tip
end

-- Versão parada, para exposição.
function RodModel.display(rod: any, cf: CFrame, parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = rod.name
	RodModel.build(rod, model)
	for _, d in model:GetDescendants() do
		if d:IsA("WeldConstraint") then
			d:Destroy()
		end
	end
	for _, d in model:GetChildren() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CFrame = cf * d.CFrame
		end
	end
	model.Parent = parent
	return model
end

return RodModel
