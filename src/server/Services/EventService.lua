-- EventService: histórico de acontecimentos da cidade e barramento interno de eventos.
-- Funcional nesta fase (alimenta o "Histórico" da interface).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))

local EventService = {
	Name = "EventService",
	Implemented = true,
	MaxHistory = 40,
}

function EventService:Init(registry)
	self.R = registry
	self.History = {}
	self.Listeners = {}
	self.LogRemote = Net.Event("Log")
end

-- kind: "info" | "good" | "bad" | "live" | "goal"
function EventService:Log(text, kind)
	local sim = self.R.SimulationService
	local entry = {
		Text = tostring(text),
		Kind = kind or "info",
		Minutes = sim and sim.GetGameMinutes and sim:GetGameMinutes() or 0,
	}
	table.insert(self.History, entry)
	if #self.History > self.MaxHistory then
		table.remove(self.History, 1)
	end
	self.LogRemote:FireAllClients(entry)
	return entry
end

function EventService:GetHistory()
	return self.History
end

function EventService:ClearHistory()
	table.clear(self.History)
end

-- Barramento simples para expansão futura (ex.: MemoryService ouvir eventos externos).
function EventService:On(eventName, callback)
	local list = self.Listeners[eventName]
	if not list then
		list = {}
		self.Listeners[eventName] = list
	end
	table.insert(list, callback)
end

function EventService:Emit(eventName, ...)
	local list = self.Listeners[eventName]
	if not list then
		return
	end
	for _, callback in ipairs(list) do
		local ok, err = pcall(callback, ...)
		if not ok then
			warn(string.format("[EventService] ouvinte de %s falhou: %s", eventName, tostring(err)))
		end
	end
end

return EventService
