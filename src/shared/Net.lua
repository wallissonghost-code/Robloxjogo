-- Remotes do jogo. O servidor cria (Net.Setup); o cliente apenas aguarda (Net.Event / Net.Function).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = {}

local FOLDER_NAME = "Remotes"

-- Servidor -> cliente
Net.EventNames = {
	"CityDelta", -- alterações em construções/estradas
	"Stats", -- painel de indicadores (a cada hora de jogo)
	"Log", -- histórico de acontecimentos
	"Toast", -- mensagens curtas para o jogador
	"LiveStatus", -- estatísticas da fila de eventos externos (apenas desenvolvedor)
}

-- Cliente -> servidor (com resposta)
Net.FunctionNames = {
	"CityRequest", -- construir, estrada, demolir, melhorar, velocidade
	"GetSnapshot", -- estado completo ao entrar
	"DevRequest", -- painel de testes do desenvolvedor
}

function Net.Setup()
	local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
	end
	for _, name in ipairs(Net.EventNames) do
		if not folder:FindFirstChild(name) then
			local remote = Instance.new("RemoteEvent")
			remote.Name = name
			remote.Parent = folder
		end
	end
	for _, name in ipairs(Net.FunctionNames) do
		if not folder:FindFirstChild(name) then
			local remote = Instance.new("RemoteFunction")
			remote.Name = name
			remote.Parent = folder
		end
	end
	folder.Parent = ReplicatedStorage
	return folder
end

function Net.Event(name)
	return ReplicatedStorage:WaitForChild(FOLDER_NAME):WaitForChild(name)
end

function Net.Function(name)
	return ReplicatedStorage:WaitForChild(FOLDER_NAME):WaitForChild(name)
end

return Net
