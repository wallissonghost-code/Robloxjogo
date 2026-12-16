-- DevPanel: painel de testes EXCLUSIVO do desenvolvedor para simular eventos externos
-- (sem custo e sem conexão com o TikTok). O servidor confere a permissão a cada envio.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))

local Theme = require(script.Parent:WaitForChild("Theme"))

local DevPanel = {}

local C = Theme.Colors
local New = Theme.New
local L = Config.LiveEvents
local W, H = 270, 262

function DevPanel:Init(app, hud)
	self.App = app
	self.Hud = hud
	self.Enabled = false
	self.Open = false
	self.TypeIndex = 1
	self.Counter = 0
	self.LastPayload = nil

	self.Toggle = hud:Scaled(Theme.Button({
		Name = "DevToggle",
		Text = "🧪 DEV",
		TextSize = 12,
		BackgroundColor3 = Color3.fromRGB(110, 60, 150),
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.fromOffset(8, 200),
		Size = UDim2.fromOffset(64, 28),
		Visible = false,
		Parent = hud.Gui,
	}))
	self.Toggle.Activated:Connect(function()
		self.Open = not self.Open
		self.Frame.Visible = self.Open
		if self.Open then
			self:_requestStatus()
		end
	end)

	self.Frame = hud:Scaled(Theme.Panel({
		Name = "DevPanel",
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.fromOffset(8, 232),
		Size = UDim2.fromOffset(W, H),
		Visible = false,
		Parent = hud.Gui,
	}))
	New("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 5), Parent = self.Frame })
	Theme.Padding(8).Parent = self.Frame

	local order = 0
	local function nextOrder()
		order += 1
		return order
	end
	Theme.Label({
		Text = "Simulador de eventos da LIVE (teste)",
		Font = Theme.FontBold,
		TextSize = 12,
		TextColor3 = C.Live,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(1, 0, 0, 16),
		LayoutOrder = nextOrder(),
		Parent = self.Frame,
	})
	self.TypeBtn = Theme.Button({ Text = "", TextSize = 12, Size = UDim2.new(1, 0, 0, 28), LayoutOrder = nextOrder(), Parent = self.Frame })
	self.TypeBtn.Activated:Connect(function()
		self.TypeIndex = (self.TypeIndex % #L.Order) + 1
		self:_updateType()
	end)

	local function input(placeholder, text)
		return New("TextBox", {
			PlaceholderText = placeholder,
			Text = text,
			ClearTextOnFocus = false,
			Font = Theme.Font,
			TextSize = 12,
			TextColor3 = C.Text,
			PlaceholderColor3 = C.Muted,
			BackgroundColor3 = C.PanelAlt,
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, 26),
			LayoutOrder = nextOrder(),
			Parent = self.Frame,
		}, { Theme.Corner(6) })
	end
	self.NameBox = input("Nome do espectador", "Espectador Teste")
	self.ValueBox = input("Valor do presente (moedas)", "10")

	local row = New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 28), LayoutOrder = nextOrder(), Parent = self.Frame }, {
		New("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local send = Theme.Button({ Text = "Enviar", TextSize = 12, BackgroundColor3 = Color3.fromRGB(40, 140, 80), Size = UDim2.new(0.34, -3, 1, 0), LayoutOrder = 1, Parent = row })
	local dup = Theme.Button({ Text = "Repetir ID", TextSize = 11, Size = UDim2.new(0.33, -3, 1, 0), LayoutOrder = 2, Parent = row })
	local burst = Theme.Button({ Text = "Rajada x5", TextSize = 11, Size = UDim2.new(0.33, -3, 1, 0), LayoutOrder = 3, Parent = row })
	send.Activated:Connect(function()
		self:_send(self:_newPayload())
	end)
	dup.Activated:Connect(function()
		if self.LastPayload then
			self:_send(self.LastPayload)
		else
			self.Hud:Toast("Envie um evento primeiro", "bad")
		end
	end)
	burst.Activated:Connect(function()
		for _ = 1, 5 do
			self:_send(self:_newPayload())
		end
	end)

	self.Result = Theme.Label({ Text = "", TextSize = 11, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, 0, 0, 28), LayoutOrder = nextOrder(), Parent = self.Frame })
	self.StatusLabel = Theme.Label({ Text = "", TextSize = 11, TextColor3 = C.Muted, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Size = UDim2.new(1, 0, 0, 56), LayoutOrder = nextOrder(), Parent = self.Frame })
	self:_updateType()
end

function DevPanel:_updateType()
	local key = L.Order[self.TypeIndex]
	local def = L.Types[key]
	self.TypeBtn.Text = string.format("◀ %s ▶", def.Label)
	self.TypeBtn.TextColor3 = def.Kind == "ajuda" and C.Good or C.Bad
end

function DevPanel:_newPayload()
	self.Counter += 1
	local name = self.NameBox.Text
	local viewer = string.gsub(string.lower(name), "[^%w]", "")
	if viewer == "" then
		viewer = "anon"
	end
	local payload = {
		eventId = string.format("dev-%d-%d-%d", game.Players.LocalPlayer.UserId, os.time(), self.Counter),
		viewerId = "dev-" .. string.sub(viewer, 1, 40),
		displayName = name,
		eventType = L.Order[self.TypeIndex],
		giftValue = tonumber(self.ValueBox.Text) or 0,
		timestamp = os.time(),
	}
	self.LastPayload = payload
	return payload
end

function DevPanel:_send(payload)
	task.spawn(function()
		local ok, result = pcall(function()
			return Net.Function("DevRequest"):InvokeServer("live", payload)
		end)
		if not ok or type(result) ~= "table" then
			self.Result.Text = "Sem resposta do servidor"
			self.Result.TextColor3 = C.Bad
			return
		end
		self.Result.Text = string.format("%s (%s)", tostring(result.Message), tostring(result.Code))
		self.Result.TextColor3 = result.Ok and C.Good or C.Warn
		if result.Status then
			self:_showStatus(result.Status)
		end
	end)
end

function DevPanel:_requestStatus()
	task.spawn(function()
		local ok, result = pcall(function()
			return Net.Function("DevRequest"):InvokeServer("status", {})
		end)
		if ok and type(result) == "table" and result.Status then
			self:_showStatus(result.Status)
		end
	end)
end

function DevPanel:_showStatus(s)
	self.StatusLabel.Text = string.format(
		"Recebidos %d · Aceitos %d · Processados %d\nDuplicados %d · Limitados %d · Inválidos %d\nNão autorizados %d · Falhas %d · Fila %d · Descartados %d",
		s.Received or 0,
		s.Accepted or 0,
		s.Processed or 0,
		s.Duplicates or 0,
		s.RateLimited or 0,
		s.Invalid or 0,
		s.Unauthorized or 0,
		s.Failed or 0,
		s.QueueLength or 0,
		s.DeadLetters or 0
	)
end

function DevPanel:SetEnabled(enabled)
	self.Enabled = enabled
	self.Toggle.Visible = enabled
	if not enabled then
		self.Open = false
		self.Frame.Visible = false
	end
end

function DevPanel:Start()
	Net.Event("LiveStatus").OnClientEvent:Connect(function(status)
		if self.Enabled then
			self:_showStatus(status)
		end
	end)
end

function DevPanel:Layout(Wv, Hv, s, margin, topUsed)
	local y = topUsed + 8
	-- no modo horizontal o painel fica à esquerda abaixo dos indicadores
	self.Toggle.Position = UDim2.fromOffset(margin, y)
	self.Frame.Position = UDim2.fromOffset(margin, y + 32 * s)
	local width = math.min(W, Wv - 2 * margin)
	local height = math.min(H, (Hv - (y / s) - 40 - 160))
	self.Frame.Size = UDim2.fromOffset(width, math.max(120, height))
end

return DevPanel
