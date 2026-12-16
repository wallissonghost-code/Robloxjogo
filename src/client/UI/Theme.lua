-- Theme: cores, fontes e construtores de interface compartilhados.

local Theme = {}

Theme.Colors = {
	Panel = Color3.fromRGB(22, 27, 36),
	PanelAlt = Color3.fromRGB(34, 41, 54),
	Stroke = Color3.fromRGB(70, 82, 104),
	Text = Color3.fromRGB(238, 242, 248),
	Muted = Color3.fromRGB(150, 162, 182),
	Accent = Color3.fromRGB(80, 170, 255),
	Good = Color3.fromRGB(110, 220, 140),
	Bad = Color3.fromRGB(255, 110, 100),
	Warn = Color3.fromRGB(255, 200, 80),
	Live = Color3.fromRGB(255, 120, 200),
	Goal = Color3.fromRGB(255, 215, 90),
	Selected = Color3.fromRGB(60, 120, 210),
}

Theme.KindColor = {
	info = Theme.Colors.Text,
	good = Theme.Colors.Good,
	bad = Theme.Colors.Bad,
	live = Theme.Colors.Live,
	goal = Theme.Colors.Goal,
}

Theme.Font = Enum.Font.Gotham
Theme.FontBold = Enum.Font.GothamBold

-- Cria uma instância com propriedades e filhos.
function Theme.New(className, props, children)
	local inst = Instance.new(className)
	local parent = nil
	for k, v in pairs(props or {}) do
		if k == "Parent" then
			parent = v
		else
			inst[k] = v
		end
	end
	for _, child in ipairs(children or {}) do
		child.Parent = inst
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

function Theme.Corner(radius)
	return Theme.New("UICorner", { CornerRadius = UDim.new(0, radius or 8) })
end

function Theme.Stroke(color, thickness, transparency)
	return Theme.New("UIStroke", {
		Color = color or Theme.Colors.Stroke,
		Thickness = thickness or 1,
		Transparency = transparency or 0.3,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

function Theme.Padding(all)
	local u = UDim.new(0, all)
	return Theme.New("UIPadding", { PaddingTop = u, PaddingBottom = u, PaddingLeft = u, PaddingRight = u })
end

function Theme.Panel(props)
	props = props or {}
	if props.BackgroundColor3 == nil then
		props.BackgroundColor3 = Theme.Colors.Panel
	end
	if props.BackgroundTransparency == nil then
		props.BackgroundTransparency = 0.12
	end
	props.BorderSizePixel = 0
	return Theme.New("Frame", props, { Theme.Corner(10), Theme.Stroke() })
end

function Theme.Label(props)
	props = props or {}
	props.BackgroundTransparency = 1
	if props.Font == nil then
		props.Font = Theme.Font
	end
	if props.TextColor3 == nil then
		props.TextColor3 = Theme.Colors.Text
	end
	if props.TextSize == nil then
		props.TextSize = 14
	end
	return Theme.New("TextLabel", props)
end

function Theme.Button(props)
	props = props or {}
	if props.BackgroundColor3 == nil then
		props.BackgroundColor3 = Theme.Colors.PanelAlt
	end
	props.BorderSizePixel = 0
	props.AutoButtonColor = true
	if props.Font == nil then
		props.Font = Theme.FontBold
	end
	if props.TextColor3 == nil then
		props.TextColor3 = Theme.Colors.Text
	end
	if props.TextSize == nil then
		props.TextSize = 14
	end
	return Theme.New("TextButton", props, { Theme.Corner(8) })
end

return Theme
