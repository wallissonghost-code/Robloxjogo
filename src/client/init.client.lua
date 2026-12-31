-- Interface: moedas, botão de pescar, cartão do peixe e menu da loja.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rods = require(Shared:WaitForChild("Rods"))
local RodModel = require(Shared:WaitForChild("RodModel"))
local format = require(Shared:WaitForChild("Format"))
local remote = ReplicatedStorage:WaitForChild("PescaRemote") :: RemoteEvent

local player = Players.LocalPlayer
local FONT = Enum.Font.FredokaOne
local NAVY = Color3.fromRGB(24, 42, 62)
local CARD = Color3.fromRGB(38, 62, 88)
local GREEN = Color3.fromRGB(45, 165, 85)
local BLUE = Color3.fromRGB(35, 125, 205)
local RED = Color3.fromRGB(225, 60, 55)
local GREY = Color3.fromRGB(85, 98, 112)
local WHITE = Color3.new(1, 1, 1)
local GOLD = Color3.fromRGB(255, 215, 90)

local function new(class: string, props: { [string]: any }, parent: Instance?): any
	local object = Instance.new(class) :: any
	for key, value in props do
		object[key] = value
	end
	object.Parent = parent
	return object
end

local function round(object: GuiObject, radius: number)
	new("UICorner", { CornerRadius = UDim.new(0, radius) }, object)
end

local function label(props: { [string]: any }, parent: Instance): TextLabel
	local object = new("TextLabel", { BackgroundTransparency = 1, Font = FONT, TextColor3 = WHITE, TextSize = 20 })
	for key, value in props do
		object[key] = value
	end
	object.Parent = parent
	return object
end

local function button(props: { [string]: any }, parent: Instance): TextButton
	local object = new("TextButton", { Font = FONT, TextColor3 = WHITE, TextSize = 18, BorderSizePixel = 0 })
	for key, value in props do
		object[key] = value
	end
	object.Parent = parent
	round(object, 12)
	return object
end

local gui = new("ScreenGui", { Name = "PescaGui", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })

local function sound(id: string, volume: number, speed: number): Sound
	return new("Sound", { SoundId = id, Volume = volume, PlaybackSpeed = speed }, gui)
end
local splashSound = sound("rbxasset://sounds/impact_water.mp3", 0.5, 1.2)
local biteSound = sound("rbxasset://sounds/electronicpingshort.wav", 0.8, 1.5)
local coinSound = sound("rbxasset://sounds/electronicpingshort.wav", 0.6, 1)

-- Moedas, sorte e mochila -------------------------------------------------
local hud = new("Frame", { Size = UDim2.fromOffset(170, 112), Position = UDim2.fromOffset(12, 8), BackgroundTransparency = 1 }, gui)
new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, hud)
local function pill(order: number, color: Color3): TextLabel
	local object = label({
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 32),
		BackgroundTransparency = 0.15,
		BackgroundColor3 = NAVY,
		TextColor3 = color,
		TextSize = 18,
	}, hud)
	round(object, 16)
	return object
end
local coinsPill = pill(1, GOLD)
local luckPill = pill(2, Color3.fromRGB(140, 240, 150))
local bagPill = pill(3, WHITE)

-- Botão principal ---------------------------------------------------------
local fishButton = button({
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -18),
	Size = UDim2.fromOffset(190, 64),
	BackgroundColor3 = BLUE,
	Text = "🎣 PESCAR",
	TextSize = 26,
}, gui)
local fishScale = new("UIScale", {}, fishButton)

-- Avisos ------------------------------------------------------------------
local toast = label({
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 10),
	Size = UDim2.new(0.5, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 0.1,
	BackgroundColor3 = NAVY,
	TextSize = 18,
	TextWrapped = true,
	Visible = false,
	ZIndex = 20,
}, gui)
round(toast, 12)
new("UIPadding", {
	PaddingTop = UDim.new(0, 9),
	PaddingBottom = UDim.new(0, 9),
	PaddingLeft = UDim.new(0, 12),
	PaddingRight = UDim.new(0, 12),
}, toast)
new("UISizeConstraint", { MaxSize = Vector2.new(420, math.huge) }, toast)
local function placeToast() -- em tela estreita, desce para não cobrir as moedas
	toast.Position = UDim2.new(0.5, 0, 0, if gui.AbsoluteSize.X < 700 then 128 else 10)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeToast)
local toastTurn = 0
local function showToast(text: string)
	toastTurn += 1
	local turn = toastTurn
	toast.Text = text
	toast.Visible = true
	task.delay(3.2, function()
		if turn == toastTurn then
			toast.Visible = false
		end
	end)
end

-- Cartão do que foi pescado -----------------------------------------------
local card = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.42),
	Size = UDim2.fromOffset(270, 172),
	BackgroundColor3 = NAVY,
	Visible = false,
	ZIndex = 5,
}, gui)
round(card, 18)
local cardStroke = new("UIStroke", { Thickness = 4 }, card)
local cardScale = new("UIScale", {}, card)
local cardIcon = label({ Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 66), TextSize = 56 }, card)
local cardName = label({ Position = UDim2.fromOffset(8, 76), Size = UDim2.new(1, -16, 0, 28), TextScaled = true }, card)
new("UITextSizeConstraint", { MaxTextSize = 24 }, cardName)
local cardRarity = label({ Position = UDim2.fromOffset(0, 106), Size = UDim2.new(1, 0, 0, 24), TextSize = 18 }, card)
local cardValue = label({ Position = UDim2.fromOffset(0, 134), Size = UDim2.new(1, 0, 0, 26), TextSize = 20, TextColor3 = GOLD }, card)
local cardTurn = 0
local function showCatch(catch: any, isNew: boolean)
	cardTurn += 1
	local turn = cardTurn
	local color = Color3.fromRGB(catch.color[1], catch.color[2], catch.color[3])
	cardStroke.Color = color
	cardIcon.Text = catch.icon
	cardName.Text = catch.name
	cardRarity.Text = catch.rarity .. (if isNew then "  •  NOVO!" else "")
	cardRarity.TextColor3 = color
	cardValue.Text = `{(string.gsub(tostring(catch.kg), "%.", ","))} kg  •  💰 {format(catch.value)}`
	card.Visible = true
	cardScale.Scale = 0.5
	TweenService:Create(cardScale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(2.4, function()
		if turn == cardTurn then
			card.Visible = false
		end
	end)
end

-- Loja --------------------------------------------------------------------
local shop = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(0.94, 0.94),
	BackgroundColor3 = NAVY,
	Visible = false,
	Active = true,
	ZIndex = 10,
}, gui)
new("UISizeConstraint", { MaxSize = Vector2.new(720, 560) }, shop)
round(shop, 18)
label({
	Position = UDim2.fromOffset(16, 8),
	Size = UDim2.new(0.45, 0, 0, 44),
	Text = "Varas do Tião",
	TextSize = 24,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextTruncate = Enum.TextTruncate.AtEnd,
}, shop)
local closeButton = button({
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -8, 0, 8),
	Size = UDim2.fromOffset(44, 44),
	BackgroundColor3 = RED,
	Text = "X",
	TextSize = 22,
}, shop)
local sellButton = button({
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -60, 0, 8),
	Size = UDim2.new(0.45, -20, 0, 44),
	BackgroundColor3 = GREEN,
	TextScaled = true,
}, shop)
new("UITextSizeConstraint", { MaxTextSize = 18 }, sellButton)
new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }, sellButton)

local scroll = new("ScrollingFrame", {
	Position = UDim2.fromOffset(10, 60),
	Size = UDim2.new(1, -20, 1, -70),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 6,
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollingDirection = Enum.ScrollingDirection.Y,
}, shop)
new("UIGridLayout", {
	CellSize = UDim2.fromOffset(156, 178),
	CellPadding = UDim2.fromOffset(8, 8),
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	SortOrder = Enum.SortOrder.LayoutOrder,
}, scroll)

local state: any = nil
local rodButtons: { [string]: TextButton } = {}

for i, rod in Rods.list do
	local item = new("Frame", { LayoutOrder = i, BackgroundColor3 = CARD }, scroll)
	round(item, 14)
	local view = new("ViewportFrame", {
		Position = UDim2.fromOffset(6, 4),
		Size = UDim2.new(1, -12, 0, 62),
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(190, 190, 190),
		LightColor = WHITE,
	}, item)
	RodModel.display(rod, CFrame.new(0, 0, 0), view)
	local camera = new("Camera", { FieldOfView = 30 }, view)
	-- olha a vara de lado, levemente inclinada
	camera.CFrame = CFrame.lookAt(Vector3.new(7.5, 0, -3), Vector3.new(0, 0, -3)) * CFrame.Angles(0, 0, math.rad(-18))
	view.CurrentCamera = camera

	local title = label({ Position = UDim2.fromOffset(6, 68), Size = UDim2.new(1, -12, 0, 22), Text = rod.name, TextScaled = true }, item)
	new("UITextSizeConstraint", { MaxTextSize = 17 }, title)
	label({
		Position = UDim2.fromOffset(0, 90),
		Size = UDim2.new(1, 0, 0, 20),
		Text = `🍀 Sorte {(string.gsub(tostring(rod.luck), "%.", ","))}x`,
		TextColor3 = Color3.fromRGB(140, 240, 150),
		TextSize = 16,
	}, item)
	label({
		Position = UDim2.fromOffset(0, 110),
		Size = UDim2.new(1, 0, 0, 20),
		Text = if rod.price == 0 then "Grátis" else `💰 {format(rod.price)}`,
		TextColor3 = GOLD,
		TextSize = 16,
	}, item)
	local buy = button({ Position = UDim2.new(0, 8, 1, -44), Size = UDim2.new(1, -16, 0, 38), TextSize = 16 }, item)
	rodButtons[rod.id] = buy
	buy.Activated:Connect(function()
		if state then
			remote:FireServer(if state.owned[rod.id] then "Equip" else "Buy", rod.id)
		end
	end)
end

local function render()
	if not state then
		return
	end
	local luck = Rods.byId[state.equipped].luck
	coinsPill.Text = `💰 {format(state.coins)}`
	luckPill.Text = `🍀 Sorte {(string.gsub(tostring(luck), "%.", ","))}x`
	bagPill.Text = `🐟 {state.bagCount} na mochila`
	sellButton.Text = if state.bagCount > 0 then `Vender tudo 💰 {format(state.bagValue)}` else "Mochila vazia"
	sellButton.BackgroundColor3 = if state.bagCount > 0 then GREEN else GREY
	for _, rod in Rods.list do
		local object = rodButtons[rod.id]
		if state.equipped == rod.id then
			object.Text, object.BackgroundColor3 = "Equipada", GREY
		elseif state.owned[rod.id] then
			object.Text, object.BackgroundColor3 = "Equipar", BLUE
		elseif state.coins >= rod.price then
			object.Text, object.BackgroundColor3 = "Comprar", GREEN
		else
			object.Text, object.BackgroundColor3 = "Falta moeda", GREY
		end
	end
end

local function setShop(open: boolean)
	shop.Visible = open
	fishButton.Visible = not open
	hud.Visible = not open
end
closeButton.Activated:Connect(function()
	setShop(false)
end)
sellButton.Activated:Connect(function()
	remote:FireServer("SellAll")
end)

-- fecha a loja se o jogador for embora
task.spawn(function()
	local Config = require(Shared:WaitForChild("Config"))
	while true do
		task.wait(0.5)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if shop.Visible and (not root or (root.Position - Config.SHOP_POSITION).Magnitude > Config.SHOP_RANGE - 2) then
			setShop(false)
		end
	end
end)

-- Pescar ------------------------------------------------------------------
local mode = "idle" -- idle | waiting | bite
local pulse: Tween? = nil
local function setMode(newMode: string)
	mode = newMode
	if pulse then
		pulse:Cancel()
		pulse = nil
	end
	fishScale.Scale = 1
	if mode == "idle" then
		fishButton.Text, fishButton.BackgroundColor3 = "🎣 PESCAR", BLUE
	elseif mode == "waiting" then
		fishButton.Text, fishButton.BackgroundColor3 = "Aguarde...", GREY
	else
		fishButton.Text, fishButton.BackgroundColor3 = "❗ PUXA!", RED
		pulse = TweenService:Create(fishScale, TweenInfo.new(0.18, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.2 })
		assert(pulse):Play()
	end
end

local function pressFish()
	if shop.Visible then
		return
	end
	remote:FireServer(if mode == "idle" then "Cast" else "Reel")
end
fishButton.Activated:Connect(pressFish)
ContextActionService:BindAction("Pescar", function(_, inputState)
	if inputState == Enum.UserInputState.Begin then
		pressFish()
	end
	return Enum.ContextActionResult.Sink
end, false, Enum.KeyCode.F, Enum.KeyCode.ButtonR2)

-- Mensagens do servidor ---------------------------------------------------
local events: { [string]: (any, any) -> () } = {
	State = function(data)
		state = data
		render()
	end,
	Toast = showToast,
	OpenShop = function()
		render()
		setShop(true)
	end,
	Cast = function()
		card.Visible = false
		splashSound:Play()
		setMode("waiting")
	end,
	Bite = function()
		biteSound:Play()
		setMode("bite")
	end,
	End = function(message)
		setMode("idle")
		if message then
			showToast(message)
		end
	end,
	Caught = function(catch, isNew)
		setMode("idle")
		splashSound:Play()
		showCatch(catch, isNew)
	end,
	Sold = function(earned)
		coinSound:Play()
		showToast(`Você vendeu tudo por 💰 {format(earned)}!`)
	end,
}
player.CharacterAdded:Connect(function()
	setMode("idle")
	setShop(false)
end)

gui.Parent = player:WaitForChild("PlayerGui")
remote.OnClientEvent:Connect(function(event, a, b)
	local handler = events[event]
	if handler then
		handler(a, b)
	end
end)
remote:FireServer("Ready")
showToast("Vá até o lago e toque em PESCAR. Venda os peixes na lojinha do Seu Tião!")

task.spawn(function() -- a vara já fica na mão, então a barra de itens não é necessária
	for _ = 1, 10 do
		if pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Backpack, false) then
			break
		end
		task.wait(0.5)
	end
end)
