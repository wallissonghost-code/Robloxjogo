-- LiveIntegrationService: recebimento de eventos externos (ajuda/sabotagem dos espectadores).
--
-- Pipeline: fonte autenticada -> validação do esquema -> deduplicação por eventId ->
--           limite por espectador / intervalo de sabotagem -> fila -> processamento a intervalos
--           (com novas tentativas e "dead letter") -> efeito na cidade -> histórico.
--
-- Fontes registradas nesta fase: apenas "dev_panel" (simulação gratuita pelo desenvolvedor).
-- A conexão real com o TikTok LIVE NÃO existe ainda: deverá ser registrada com RegisterSource
-- depois de verificar os métodos de integração permitidos pelas plataformas (ver README).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local Format = require(Shared:WaitForChild("Format"))

local LiveIntegrationService = {
	Name = "LiveIntegrationService",
	Implemented = true, -- pipeline funcional com a fonte de testes; integração real pendente
}

local L = Config.LiveEvents
local LIMITS = L.Limits
local SCHEMA = L.Schema

function LiveIntegrationService:Init(registry)
	self.R = registry
	self.Sources = {}
	self.Seen = {} -- eventId -> os.clock()
	self.SeenCount = 0
	self.Queue = {}
	self.QueueHead = 1
	self.QueueTail = 0
	self.ViewerHits = {} -- viewerId -> { tempos }
	self.LastSabotage = {} -- tipo -> os.clock()
	self.DeadLetters = {}
	self.Stats = {
		Received = 0,
		Accepted = 0,
		Duplicates = 0,
		RateLimited = 0,
		Invalid = 0,
		Unauthorized = 0,
		QueueFull = 0,
		Processed = 0,
		Retried = 0,
		Failed = 0,
	}
	self.StatusRemote = Net.Event("LiveStatus")
	self._statusQueued = false

	-- Fonte de testes: somente desenvolvedores (Studio, dono do jogo ou lista em Config).
	self:RegisterSource("dev_panel", function(context)
		return context.Player ~= nil and registry.MayorService:IsDeveloper(context.Player)
	end)
end

-- authenticate(context) -> boolean. context traz dados da origem (ex.: Player, assinatura).
function LiveIntegrationService:RegisterSource(name, authenticate)
	self.Sources[name] = authenticate
end

function LiveIntegrationService:Start()
	task.spawn(function()
		local lastCleanup = os.clock()
		while true do
			task.wait(LIMITS.ProcessIntervalSeconds)
			self:ProcessNext()
			if os.clock() - lastCleanup > 30 then
				lastCleanup = os.clock()
				self:_cleanup()
			end
		end
	end)
end

local function sanitizeName(name)
	name = string.gsub(name, "[%c]", "")
	name = string.gsub(name, "^%s+", "")
	name = string.gsub(name, "%s+$", "")
	if utf8.len(name) == nil then
		return nil
	end
	if utf8.len(name) > SCHEMA.MaxNameLength then
		name = string.sub(name, 1, utf8.offset(name, SCHEMA.MaxNameLength + 1) - 1)
	end
	if name == "" then
		return nil
	end
	return name
end

local function validId(v)
	return type(v) == "string" and #v >= 1 and #v <= SCHEMA.MaxIdLength and string.match(v, "^[%w%-_:%.]+$") ~= nil
end

-- Valida e normaliza. Retorna evento ou nil, motivo.
function LiveIntegrationService:Validate(raw)
	if type(raw) ~= "table" then
		return nil, "Formato inválido"
	end
	if not validId(raw.eventId) then
		return nil, "eventId inválido"
	end
	if not validId(raw.viewerId) then
		return nil, "viewerId inválido"
	end
	if type(raw.displayName) ~= "string" then
		return nil, "displayName inválido"
	end
	local name = sanitizeName(raw.displayName)
	if not name then
		return nil, "displayName vazio ou inválido"
	end
	if type(raw.eventType) ~= "string" or not L.Types[raw.eventType] then
		return nil, "Tipo de evento desconhecido"
	end
	local value = raw.giftValue
	if type(value) ~= "number" or value ~= value or value < 0 or value > SCHEMA.MaxGiftValue then
		return nil, "giftValue fora do intervalo"
	end
	local ts = raw.timestamp
	if type(ts) ~= "number" or ts ~= ts or math.abs(ts - os.time()) > SCHEMA.MaxClockSkewSeconds then
		return nil, "timestamp inválido"
	end
	return {
		EventId = raw.eventId,
		ViewerId = raw.viewerId,
		DisplayName = name,
		EventType = raw.eventType,
		GiftValue = math.floor(value),
		Timestamp = math.floor(ts),
	}
end

-- Ponto de entrada de qualquer fonte. Retorna ok, código, mensagem.
function LiveIntegrationService:Submit(raw, context)
	local stats = self.Stats
	stats.Received += 1
	local source = context and context.Source
	local authenticate = source and self.Sources[source]
	if not authenticate or not authenticate(context) then
		stats.Unauthorized += 1
		self:_queueStatus()
		return false, "unauthorized", "Fonte não autorizada"
	end

	local event, reason = self:Validate(raw)
	if not event then
		stats.Invalid += 1
		self:_queueStatus()
		return false, "invalid", reason
	end

	if self.Seen[event.EventId] then
		stats.Duplicates += 1
		self:_queueStatus()
		return false, "duplicate", "Evento duplicado ignorado"
	end

	local now = os.clock()
	local hits = self.ViewerHits[event.ViewerId]
	if not hits then
		hits = {}
		self.ViewerHits[event.ViewerId] = hits
	end
	for i = #hits, 1, -1 do
		if now - hits[i] > LIMITS.ViewerWindowSeconds then
			table.remove(hits, i)
		end
	end
	if #hits >= LIMITS.ViewerMaxPerWindow then
		stats.RateLimited += 1
		self:_queueStatus()
		return false, "rate_limited", "Limite de frequência do espectador"
	end

	local def = L.Types[event.EventType]
	if def.Kind == "sabotagem" then
		local last = self.LastSabotage[event.EventType]
		if last and now - last < LIMITS.SabotageCooldownSeconds then
			stats.RateLimited += 1
			self:_queueStatus()
			return false, "cooldown", "Sabotagem em intervalo de espera"
		end
	end

	if self:QueueLength() >= LIMITS.QueueMaxLength then
		stats.QueueFull += 1
		self:_queueStatus()
		return false, "queue_full", "Fila cheia"
	end

	-- Aceito: marca como visto e entra na fila.
	self.Seen[event.EventId] = now
	self.SeenCount += 1
	table.insert(hits, now)
	if def.Kind == "sabotagem" then
		self.LastSabotage[event.EventType] = now
	end
	self:_push({ Event = event, Attempts = 0, Source = source })
	stats.Accepted += 1
	self:_queueStatus()
	return true, "queued", "Evento na fila"
end

-- Fila FIFO com índices explícitos (sem depender de # em tabela com buracos).
function LiveIntegrationService:QueueLength()
	return self.QueueTail - self.QueueHead + 1
end

function LiveIntegrationService:_push(item)
	self.QueueTail += 1
	self.Queue[self.QueueTail] = item
end

function LiveIntegrationService:_pop()
	if self.QueueHead > self.QueueTail then
		return nil
	end
	local item = self.Queue[self.QueueHead]
	self.Queue[self.QueueHead] = nil
	self.QueueHead += 1
	if self.QueueHead > self.QueueTail then
		self.QueueHead = 1
		self.QueueTail = 0
	end
	return item
end

-- Filtra o nome do espectador com o filtro de texto do Roblox antes de exibir.
function LiveIntegrationService:_filterName(name)
	local mayor = self.R.MayorService:GetMayor()
	local fromUser = mayor and mayor.UserId or (Players:GetPlayers()[1] and Players:GetPlayers()[1].UserId)
	if not fromUser then
		return "Espectador"
	end
	local ok, result = pcall(function()
		local filtered = TextService:FilterStringAsync(name, fromUser, Enum.TextFilterContext.PublicChat)
		return filtered:GetNonChatStringForBroadcastAsync()
	end)
	if ok and type(result) == "string" and result ~= "" then
		return result
	end
	return "Espectador"
end

function LiveIntegrationService:ProcessNext()
	local item = self:_pop()
	if not item then
		return
	end
	item.Attempts += 1
	local ok, err = pcall(self.Apply, self, item.Event)
	if ok then
		self.Stats.Processed += 1
	elseif item.Attempts <= LIMITS.MaxRetries then
		self.Stats.Retried += 1
		self:_push(item)
		warn("[Live] falha ao aplicar evento, nova tentativa: " .. tostring(err))
	else
		self.Stats.Failed += 1
		table.insert(self.DeadLetters, { Event = item.Event, Error = tostring(err), At = os.time() })
		if #self.DeadLetters > LIMITS.DeadLetterMax then
			table.remove(self.DeadLetters, 1)
		end
		warn("[Live] evento descartado após tentativas: " .. tostring(err))
	end
	self:_queueStatus()
end

-- Aplica o efeito usando apenas sistemas já funcionais.
function LiveIntegrationService:Apply(event)
	local def = L.Types[event.EventType]
	local R = self.R
	local name = self:_filterName(event.DisplayName)
	local value = event.GiftValue
	local parts = {}

	if def.Money then
		local m = def.Money
		local amount = math.clamp(m.Base + value * m.PerGift, m.Min, m.Max)
		if amount > 0 then
			R.EconomyService:Add(amount)
			table.insert(parts, "+" .. Format.Money(amount))
		else
			local want = -amount
			if def.MaxBalanceShare then
				want = math.min(want, math.floor(math.max(0, R.EconomyService.Balance) * def.MaxBalanceShare))
			end
			local taken = R.EconomyService:Remove(want)
			table.insert(parts, "-" .. Format.Money(taken))
		end
	end
	if def.Approval then
		local a = def.Approval
		local delta = a.Base + value * a.PerGift
		delta = math.clamp(delta, -a.Max, a.Max)
		R.PopulationService:AdjustApproval(delta)
		table.insert(parts, string.format("aprovação %s%d", delta >= 0 and "+" or "", math.floor(delta + (delta >= 0 and 0.5 or -0.5))))
	end
	if def.Utility then
		local u = def.Utility
		R.UtilityService:AddModifier(u.Resource, u.Multiplier, u.DurationHours, def.Label)
		local resource = u.Resource == "power" and "energia" or "água"
		table.insert(parts, string.format("%s x%s por %dh", resource, tostring(u.Multiplier), u.DurationHours))
	end

	local icon = def.Kind == "ajuda" and "🎁" or "💣"
	R.EventService:Log(string.format("%s %s — %s (%s)", icon, name, def.Label, table.concat(parts, ", ")), def.Kind == "ajuda" and "good" or "bad")
	R.EventService:Emit("LiveEvent", event, def)
end

function LiveIntegrationService:_cleanup()
	local now = os.clock()
	for id, t in pairs(self.Seen) do
		if now - t > LIMITS.DedupeTtlSeconds then
			self.Seen[id] = nil
			self.SeenCount -= 1
		end
	end
	if self.SeenCount > LIMITS.DedupeMaxEntries then
		-- remove os mais antigos até voltar ao limite
		local list = {}
		for id, t in pairs(self.Seen) do
			table.insert(list, { id, t })
		end
		table.sort(list, function(a, b)
			return a[2] < b[2]
		end)
		for i = 1, #list - LIMITS.DedupeMaxEntries do
			self.Seen[list[i][1]] = nil
			self.SeenCount -= 1
		end
	end
	for viewer, hits in pairs(self.ViewerHits) do
		if #hits == 0 or now - hits[#hits] > LIMITS.ViewerWindowSeconds then
			self.ViewerHits[viewer] = nil
		end
	end
end

function LiveIntegrationService:GetStatus()
	local s = table.clone(self.Stats)
	s.QueueLength = self:QueueLength()
	s.DeadLetters = #self.DeadLetters
	return s
end

-- Envia estatísticas da fila apenas aos desenvolvedores (no máximo 2x por segundo).
function LiveIntegrationService:_queueStatus()
	if self._statusQueued then
		return
	end
	self._statusQueued = true
	task.delay(0.5, function()
		self._statusQueued = false
		local status = self:GetStatus()
		for _, player in ipairs(Players:GetPlayers()) do
			if player:GetAttribute("IsDeveloper") then
				self.StatusRemote:FireClient(player, status)
			end
		end
	end)
end

return LiveIntegrationService
