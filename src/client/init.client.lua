-- Ponto de entrada do cliente: junta hotbar, mochila, loja e botão de pesca.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local FishingAreas = require(Shared:WaitForChild("FishingAreas"))
local format = require(Shared:WaitForChild("Format"))
local remote = ReplicatedStorage:WaitForChild("PescaRemote") :: RemoteEvent

local Ui = require(script:WaitForChild("Ui"))
local Layout = require(script:WaitForChild("Layout"))
local Hotbar = require(script:WaitForChild("Hotbar"))
local Backpack = require(script:WaitForChild("Backpack"))
local Shop = require(script:WaitForChild("Shop"))
local FishButton = require(script:WaitForChild("FishButton"))
local Feedback = require(script:WaitForChild("Feedback"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local gui = Ui.new("ScreenGui", {
	Name = "PescaGui",
	DisplayOrder = 5, -- acima da área de toque do joystick
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, playerGui)

local function sound(id: string, volume: number, speed: number): Sound
	return Ui.new("Sound", { SoundId = id, Volume = volume, PlaybackSpeed = speed }, gui)
end
local splashSound = sound("rbxasset://sounds/impact_water.mp3", 0.5, 1.2)
local biteSound = sound("rbxasset://sounds/electronicpingshort.wav", 0.8, 1.5)
local coinSound = sound("rbxasset://sounds/electronicpingshort.wav", 0.6, 1)

local state: any = nil
local fishing = "idle" -- idle | waiting | bite
local hotbar, backpack, shop, fishButton
local feedback = Feedback.new(gui)

local function render()
	if state then
		feedback.render(state)
		hotbar.render(state, backpack.panel.open)
		backpack.render(state)
		shop.render(state)
	end
end

-- O botão só existe com vara na mão, perto da água e sem janela aberta.
local function updateFishButton()
	if fishing ~= "idle" then
		fishButton.setMode(fishing)
		return
	end
	local ready = state ~= nil
		and state.held ~= nil
		and string.sub(state.held, 1, 4) == "rod:"
		and not backpack.panel.open
		and not shop.panel.open
		and FishingAreas.forCharacter(player.Character) ~= nil
	fishButton.setMode(if ready then "ready" else "hidden")
end

local function openPanel(name: string?)
	backpack.setOpen(name == "bag")
	shop.panel.setOpen(name == "shop")
	feedback.setTopVisible(name == nil)
	if name then
		feedback.hideCatch()
	end
	render()
	updateFishButton()
end

local function pressSlot(slot: number)
	if not state then
		return
	end
	local key = state.slots[tostring(slot)]
	if backpack.panel.open then
		if backpack.selected then
			remote:FireServer("Assign", { slot = slot, key = backpack.selected })
			backpack.selected = nil
		elseif key then
			backpack.select(key)
		end
		return
	end
	if key then
		state.held = if state.held == key then nil else key -- resposta imediata; o servidor confirma
		render()
		remote:FireServer("Slot", slot)
	end
end

local function toggleBag()
	openPanel(if backpack.panel.open then nil else "bag")
end

local function pressFish()
	if fishing ~= "idle" then
		remote:FireServer("Reel")
	elseif fishButton.mode() == "ready" then
		remote:FireServer("Cast")
	end
end

hotbar = Hotbar.new(gui, { slot = pressSlot, bag = toggleBag })
backpack = Backpack.new(gui, {
	hold = function(key)
		remote:FireServer("Hold", key)
	end,
	unassign = function(slot)
		remote:FireServer("Unassign", slot)
	end,
	close = function()
		openPanel(nil)
	end,
})
shop = Shop.new(gui, {
	rod = function(id, owned)
		remote:FireServer(if owned then "Equip" else "Buy", id)
	end,
	sell = function()
		remote:FireServer("SellAll")
	end,
	close = function()
		openPanel(nil)
	end,
})
fishButton = FishButton.new(gui, {
	press = pressFish,
	cancel = function()
		remote:FireServer("Cancel")
	end,
})

-- Teclado e controle --------------------------------------------------------
local function bind(name: string, action: () -> (), ...: Enum.KeyCode)
	ContextActionService:BindAction(name, function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			action()
		end
		return Enum.ContextActionResult.Sink
	end, false, ...)
end
for slot, key in { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five } do
	bind("Slot" .. slot, function()
		pressSlot(slot)
	end, key)
end
bind("Mochila", toggleBag, Enum.KeyCode.B, Enum.KeyCode.Six, Enum.KeyCode.ButtonY)
bind("Pescar", pressFish, Enum.KeyCode.F, Enum.KeyCode.ButtonR2)
-- L1 e R1 passam pelos slots ocupados.
local function cycle(step: number)
	if not state or backpack.panel.open then
		return
	end
	local current = if step > 0 then 0 else Config.SLOTS + 1
	for slot = 1, Config.SLOTS do
		if state.held and state.slots[tostring(slot)] == state.held then
			current = slot
		end
	end
	for i = 1, Config.SLOTS do
		local slot = (current + step * i - 1) % Config.SLOTS + 1
		local key = state.slots[tostring(slot)]
		if key and key ~= state.held then
			pressSlot(slot)
			return
		end
	end
end
bind("SlotAnterior", function()
	cycle(-1)
end, Enum.KeyCode.ButtonL1)
bind("ProximoSlot", function()
	cycle(1)
end, Enum.KeyCode.ButtonR1)

-- Posição na tela -------------------------------------------------------------
local lastLayout = ""
-- Retângulo do botão de pulo nativo, nas coordenadas desta interface.
local function jumpRect(): Layout.Rect?
	local touchGui = playerGui:FindFirstChild("TouchGui")
	local jump = touchGui and touchGui:FindFirstChild("JumpButton", true)
	if touchGui and touchGui:IsA("ScreenGui") and touchGui.Enabled and jump and jump:IsA("GuiObject") and jump.AbsoluteSize.X > 0 then
		local at = jump.AbsolutePosition - gui.AbsolutePosition
		return { x = at.X, y = at.Y, w = jump.AbsoluteSize.X, h = jump.AbsoluteSize.Y }
	end
	return nil
end
local function layout()
	local size, jump = gui.AbsoluteSize, jumpRect()
	if size.X < 1 or size.Y < 1 then
		return
	end
	local showKeys = UserInputService.KeyboardEnabled and jump == nil
	local id = `{size.X}x{size.Y} {showKeys} {if jump then `{jump.x},{jump.y},{jump.w}` else "-"}`
	if id == lastLayout then
		return
	end
	lastLayout = id
	local result = Layout.compute(size.X, size.Y, jump)
	hotbar.layout(result, showKeys)
	backpack.layout(result)
	shop.layout(result)
	fishButton.layout(result)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
layout()

-- Mensagens do servidor ---------------------------------------------------------
local events: { [string]: (any, any) -> () } = {
	State = function(data)
		state = data
		render()
		updateFishButton()
	end,
	Toast = function(text)
		feedback.toast(text)
	end,
	OpenShop = function()
		openPanel("shop")
	end,
	Cast = function()
		feedback.hideCatch()
		splashSound:Play()
		fishing = "waiting"
		updateFishButton()
	end,
	Bite = function()
		biteSound:Play()
		fishing = "bite"
		updateFishButton()
	end,
	End = function(message)
		fishing = "idle"
		updateFishButton()
		if message then
			feedback.toast(message)
		end
	end,
	Caught = function(catch, isNew)
		fishing = "idle"
		updateFishButton()
		splashSound:Play()
		feedback.showCatch(catch, isNew)
	end,
	Sold = function(earned)
		coinSound:Play()
		feedback.toast(`Você vendeu tudo por {format(earned)} moedas.`)
	end,
}
remote.OnClientEvent:Connect(function(event, a, b)
	local handler = events[event]
	if handler then
		handler(a, b)
	end
end)
player.CharacterAdded:Connect(function()
	fishing = "idle"
	openPanel(nil)
end)
remote:FireServer("Ready")
feedback.toast("Vá até a beira do lago com a vara na mão para pescar. Venda na loja do Seu Tião.")

-- Acompanha a posição do jogador, o tamanho da tela e a distância da loja.
task.spawn(function()
	while true do
		task.wait(0.15)
		layout()
		updateFishButton()
		if shop.panel.open then
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if not root or not root:IsA("BasePart") or (root.Position - Config.SHOP_POSITION).Magnitude > Config.SHOP_RANGE - 2 then
				openPanel(nil)
			end
		end
	end
end)

-- Esconde a hotbar padrão do Roblox (a chamada pode falhar nos primeiros instantes).
task.spawn(function()
	for _ = 1, 20 do
		if pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Backpack, false) then
			break
		end
		task.wait(0.5)
	end
end)
