-- Modelo 3D simples do pescado para segurar na mão. O cabo (Handle) fica na origem.
local IconData = require(script.Parent.IconData)

local CatchModel = {}

-- { forma, tamanho, posição, cor } — formas: egg (elipse), box, rod (cilindro em pé)
local fish = {
	{ "egg", { 0.7, 1.2, 2.4 }, { 0, 0, 0 }, "a" },
	{ "box", { 0.15, 1.1, 0.6 }, { 0, 0, 1.4 }, "b" },
	{ "box", { 0.12, 0.6, 0.9 }, { 0, 0.65, 0.1 }, "b" },
	{ "egg", { 0.8, 0.2, 0.2 }, { 0, 0.15, -0.75 }, "eye" },
}
local shapes: { [string]: any } = {
	bota = { { "box", { 0.8, 1.5, 0.8 }, { 0, 0.4, 0.3 }, "a" }, { "box", { 0.8, 0.6, 1.6 }, { 0, -0.6, -0.1 }, "a" }, { "box", { 0.9, 0.15, 1.7 }, { 0, -0.95, -0.1 }, "b" } },
	caranguejo = { { "egg", { 1.8, 0.8, 1.2 }, { 0, 0, 0 }, "a" }, { "egg", { 0.6, 0.5, 0.8 }, { -1.1, 0.2, -0.6 }, "a" }, { "egg", { 0.6, 0.5, 0.8 }, { 1.1, 0.2, -0.6 }, "a" }, { "egg", { 0.18, 0.3, 0.18 }, { -0.25, 0.5, -0.4 }, "eye" }, { "egg", { 0.18, 0.3, 0.18 }, { 0.25, 0.5, -0.4 }, "eye" } },
	baiacu = { { "egg", { 1.6, 1.6, 1.6 }, { 0, 0, 0 }, "a" }, { "box", { 0.15, 0.8, 0.5 }, { 0, 0, 1 }, "b" }, { "egg", { 1.3, 0.25, 0.25 }, { 0, 0.3, -0.55 }, "eye" } },
	televisao = { { "box", { 2, 1.5, 1.1 }, { 0, 0, 0 }, "a" }, { "box", { 1.3, 1.05, 0.1 }, { 0.2, 0, -0.56 }, "b" }, { "box", { 0.08, 0.9, 0.08 }, { -0.3, 1.1, 0 }, "a" }, { "box", { 0.08, 0.9, 0.08 }, { 0.3, 1.1, 0 }, "a" } },
	polvo = { { "egg", { 1.4, 1.5, 1.4 }, { 0, 0.3, 0 }, "a" }, { "rod", { 0.25, 1.1, 0.25 }, { -0.45, -0.8, -0.3 }, "a" }, { "rod", { 0.25, 1.1, 0.25 }, { 0.45, -0.8, -0.3 }, "a" }, { "rod", { 0.25, 1.1, 0.25 }, { -0.45, -0.8, 0.3 }, "a" }, { "rod", { 0.25, 1.1, 0.25 }, { 0.45, -0.8, 0.3 }, "a" }, { "egg", { 0.8, 0.2, 0.2 }, { 0, 0.4, -0.62 }, "eye" } },
	bau = { { "box", { 2, 1, 1.3 }, { 0, -0.2, 0 }, "a" }, { "box", { 2.05, 0.45, 1.35 }, { 0, 0.5, 0 }, "a" }, { "box", { 0.4, 0.5, 0.1 }, { 0, 0.25, -0.7 }, "b" }, { "box", { 0.15, 1.5, 1.4 }, { -0.7, 0, 0 }, "b" }, { "box", { 0.15, 1.5, 1.4 }, { 0.7, 0, 0 }, "b" } },
	coroa = { { "rod", { 1.5, 0.5, 1.5 }, { 0, 0, 0 }, "a" }, { "box", { 0.25, 0.7, 0.25 }, { 0, 0.5, -0.6 }, "a" }, { "box", { 0.25, 0.7, 0.25 }, { 0, 0.5, 0.6 }, "a" }, { "box", { 0.25, 0.7, 0.25 }, { -0.6, 0.5, 0 }, "a" }, { "box", { 0.25, 0.7, 0.25 }, { 0.6, 0.5, 0 }, "a" }, { "egg", { 0.3, 0.3, 0.2 }, { 0, 0, -0.75 }, "b" } },
}
local scale: { [string]: number } = { lambari = 0.6, camarao = 0.7, pirarucu = 1.5, tubarao = 1.6, dragao = 1.7 }

function CatchModel.build(id: string, parent: Instance)
	local icon = (IconData :: any)[id]
	local size = scale[id] or 1
	local colors = {
		a = Color3.fromRGB(icon.a[1], icon.a[2], icon.a[3]),
		b = Color3.fromRGB(icon.b[1], icon.b[2], icon.b[3]),
		eye = Color3.fromRGB(25, 28, 34),
	}
	local handle: Part? = nil
	for i, spec in shapes[id] or fish do
		local s, p = spec[2], spec[3]
		local object = Instance.new("Part")
		object.Name = if i == 1 then "Handle" else "Peca"
		object.Size = Vector3.new(s[1], s[2], s[3]) * size
		object.CFrame = CFrame.new(p[1] * size, p[2] * size, p[3] * size)
		object.Color = colors[spec[4]]
		object.Material = Enum.Material.SmoothPlastic
		object.CanCollide = false
		object.CanQuery = false
		object.CanTouch = false
		object.Massless = true
		if spec[1] ~= "box" then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = if spec[1] == "egg" then Enum.MeshType.Sphere else Enum.MeshType.Cylinder
			if spec[1] == "rod" then -- o cilindro da malha é deitado no eixo X
				object.Size = Vector3.new(s[2], s[1], s[3]) * size
				object.CFrame *= CFrame.Angles(0, 0, math.rad(90))
			end
			mesh.Parent = object
		end
		object.Parent = parent
		if handle then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = handle
			weld.Part1 = object
			weld.Parent = object
		else
			handle = object
		end
	end
end

return CatchModel
