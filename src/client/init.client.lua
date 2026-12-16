-- Prefeito vs. Chat: Cidade do Caos — cliente.
-- O cliente só desenha e envia pedidos; toda a simulação é decidida pelo servidor.

local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")

local player = Players.LocalPlayer

-- Interface limpa para a transmissão (sem mochila, lista de jogadores e vida).
for _, coreType in ipairs({ Enum.CoreGuiType.Backpack, Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Health }) do
	pcall(function()
		StarterGui:SetCoreGuiEnabled(coreType, false)
	end)
end

local CityMirror = require(script:WaitForChild("CityMirror"))
local CameraController = require(script:WaitForChild("CameraController"))
local BuildController = require(script:WaitForChild("BuildController"))
local CrowdRenderer = require(script:WaitForChild("CrowdRenderer"))
local Atmosphere = require(script:WaitForChild("Atmosphere"))
local Hud = require(script:WaitForChild("UI"):WaitForChild("Hud"))

local app = {
	Mirror = CityMirror,
	Camera = CameraController,
	Build = BuildController,
	Crowd = CrowdRenderer,
	Atmosphere = Atmosphere,
	Hud = Hud,
	IsMayor = false,
	IsDeveloper = false,
}

local ORDER = { CityMirror, CameraController, BuildController, CrowdRenderer, Atmosphere, Hud }

for _, module in ipairs(ORDER) do
	module:Init(app)
end

local function updateRole()
	app.IsMayor = player:GetAttribute("IsMayor") == true
	app.IsDeveloper = player:GetAttribute("IsDeveloper") == true
	Hud:SetRole(app.IsMayor, app.IsDeveloper)
end

for _, module in ipairs(ORDER) do
	local ok, err = pcall(module.Start, module)
	if not ok then
		warn("[Cidade] Falha ao iniciar módulo do cliente: " .. tostring(err))
	end
end

player:GetAttributeChangedSignal("IsMayor"):Connect(updateRole)
player:GetAttributeChangedSignal("IsDeveloper"):Connect(updateRole)
updateRole()
