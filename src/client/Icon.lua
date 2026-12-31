-- Desenha os ícones como traços vetoriais (Path2D): fundo transparente, bordas
-- suaves e nitidez em qualquer resolução.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local IconData = require(Shared:WaitForChild("IconData"))
local Rods = require(Shared:WaitForChild("Rods"))
local Items = require(Shared:WaitForChild("Items"))
local Ui = require(script.Parent.Ui)

local Icon = {}
Icon.__index = Icon

local GRID = 24
local STROKE = 1.6 -- espessura do traço, na mesma grade

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

-- props: Position, Size, AnchorPoint... main/detail trocam as cores do desenho.
function Icon.new(name: string, props: { [string]: any }, parent: Instance, main: Color3?, detail: Color3?)
	local data = (IconData :: any)[name]
	local colors = { a = main or rgb(data.a), b = detail or rgb(data.b) }
	local frame = Ui.frame(props, parent)
	local self = setmetatable({ frame = frame, strokes = {}, dots = {}, transparency = 0 }, Icon)

	for _, stroke in data.paths do
		local points = {}
		for i = 1, #stroke[1], 2 do
			table.insert(points, Path2DControlPoint.new(UDim2.fromScale(stroke[1][i] / GRID, stroke[1][i + 1] / GRID)))
		end
		local path = Ui.new("Path2D", { Color3 = colors[stroke[2]], Closed = stroke[3] }, frame)
		path:SetControlPoints(points)
		table.insert(self.strokes, { path = path, width = stroke[4], color = colors[stroke[2]] })
	end
	for _, dot in data.dots do
		local object = Ui.frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(dot[1] / GRID, dot[2] / GRID),
			Size = UDim2.fromScale(dot[3] * 2 / GRID, dot[3] * 2 / GRID),
			BackgroundColor3 = colors[dot[4]],
			BackgroundTransparency = 0,
		}, frame)
		Ui.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, object)
		table.insert(self.dots, object)
	end

	frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:resize()
	end)
	self:resize()
	return self
end

-- Espessura de cada traço para o tamanho atual e a opacidade atual.
function Icon:thickness(stroke: any): number
	if self.transparency >= 1 then
		return 0
	end
	return math.max(1, STROKE * stroke.width * self.frame.AbsoluteSize.X / GRID)
end

function Icon:resize()
	for _, stroke in self.strokes do
		stroke.path.Thickness = self:thickness(stroke)
	end
end

-- Ícone de um item do inventário ("rod:..." ou "catch:...").
function Icon.item(key: string, props: { [string]: any }, parent: Instance)
	local item = Items.get(key) :: Items.Item
	if item.kind == "catch" then
		return Icon.new(item.id, props, parent)
	end
	local rod = Rods.byId[item.id]
	-- cores escuras ganham luz para aparecer no fundo escuro
	local function visible(c: { number }): Color3
		local h, s, v = rgb(c):ToHSV()
		return Color3.fromHSV(h, s, math.max(v, 0.62))
	end
	local icon = Icon.new("rod", props, parent, visible(rod.color), visible(rod.accent))
	if rod.emblem then
		Icon.new(rod.emblem, { Position = UDim2.fromScale(0.04, 0.02), Size = UDim2.fromScale(0.42, 0.42) }, icon.frame)
	end
	return icon
end

-- Path2D não tem transparência: o traço some afinando e escurece misturando a
-- cor com o fundo da interface.
function Icon:fade(transparency: number, info: TweenInfo?)
	self.transparency = transparency
	for _, stroke in self.strokes do
		Ui.tween(stroke.path, {
			Thickness = self:thickness(stroke),
			Color3 = stroke.color:Lerp(Ui.color.base, math.min(transparency, 0.6)),
		}, info)
	end
	for _, dot in self.dots do
		Ui.tween(dot, { BackgroundTransparency = transparency }, info)
	end
end

function Icon:destroy()
	self.frame:Destroy()
end

return Icon
