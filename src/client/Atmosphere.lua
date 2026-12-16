-- Atmosphere: sincroniza o horário do céu com o relógio da simulação (apenas visual, no cliente).
-- À noite a luz ambiente sobe para a cidade continuar legível na transmissão.

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local Atmosphere = {}

local DAY_AMBIENT = Color3.fromRGB(150, 150, 160)
local NIGHT_AMBIENT = Color3.fromRGB(175, 180, 205)

function Atmosphere:Init(app)
	self.App = app
end

function Atmosphere:Start()
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.2 then
			return
		end
		acc = 0
		local hour = (self.App.Mirror:GetClockMinutes() / 60) % 24
		Lighting.ClockTime = hour
		-- 0 de dia, 1 na noite profunda, com transição de 1 h no amanhecer e no anoitecer
		local night = 0
		if hour >= 19 or hour < 5 then
			night = 1
		elseif hour >= 18 then
			night = hour - 18
		elseif hour < 6 then
			night = 6 - hour
		end
		Lighting.OutdoorAmbient = DAY_AMBIENT:Lerp(NIGHT_AMBIENT, night)
	end)
end

return Atmosphere
