-- BuildController: ferramentas do prefeito (selecionar, construir, estrada, demolir),
-- pré-visualização com validação local e envio dos pedidos ao servidor (que decide).
--
-- Mouse: clique executa direto; arraste com a ferramenta Estrada traça o caminho.
-- Toque: o toque posiciona; o botão "Confirmar" executa (estrada: 1º toque início, 2º fim).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local Format = require(Shared:WaitForChild("Format"))
local BuildingModels = require(Shared:WaitForChild("BuildingModels"))
local GridMath = require(Shared:WaitForChild("Sim"):WaitForChild("GridMath"))

local BuildController = {
	Tool = "select", -- "select" | "build" | "road" | "demolish"
	BuildType = nil,
	Rot = 0,
}

local GRID = Config.Game.GridSize
local CELL = Config.Game.CellSize
local TOP = Config.Game.GroundTop
local DEFS = Config.Buildings.Types

local VALID = Color3.fromRGB(80, 220, 120)
local INVALID = Color3.fromRGB(235, 70, 70)
local EXISTING = Color3.fromRGB(150, 160, 175)

function BuildController:Init(app)
	self.App = app
	self.Hover = nil -- { X, Z }
	self.RoadStart = nil
	self.RoadEnd = nil
	self.Pending = false -- toque aguardando confirmação
	self.Busy = false
	self._mouseDown = nil
	self._listeners = {}
	self.Status = { Text = "", Valid = false }
end

function BuildController:OnChanged(callback)
	table.insert(self._listeners, callback)
end

function BuildController:_notify()
	for _, callback in ipairs(self._listeners) do
		task.spawn(callback)
	end
end

-- ------------------------------------------------------------ pré-visualização
local function newPlate(parent, color, transparency)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = transparency or 0.45
	p.Size = Vector3.new(CELL, 0.2, CELL)
	p.Parent = parent
	return p
end

function BuildController:Start()
	local folder = Instance.new("Folder")
	folder.Name = "ClientPreview"
	folder.Parent = workspace
	self.Folder = folder

	self.Plate = newPlate(nil, VALID)
	self.RoadPool = {}
	self.GridLines = {}
	local radius = Config.Client.GridOverlayRadius
	local length = (radius * 2 + 1) * CELL
	for i = 1, (radius * 2 + 2) * 2 do
		local line = newPlate(nil, Color3.new(1, 1, 1), 0.75)
		line.Size = i % 2 == 0 and Vector3.new(length, 0.06, 0.25) or Vector3.new(0.25, 0.06, length)
		table.insert(self.GridLines, line)
	end

	local camera = self.App.Camera
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			self._mouseDown = input.Position
			if self.Tool == "road" then
				local cell = self:_cellAt(input.Position)
				if cell then
					self.RoadStart = cell
					self.RoadEnd = cell
					self:_refresh()
				end
			end
		elseif input.UserInputType == Enum.UserInputType.Keyboard and not UserInputService:GetFocusedTextBox() then
			if input.KeyCode == Enum.KeyCode.R then
				self:Rotate()
			elseif input.KeyCode == Enum.KeyCode.Escape then
				self:SetTool("select")
			elseif input.KeyCode == Enum.KeyCode.C then
				camera:Toggle()
			end
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			local cell = self:_cellAt(input.Position)
			local last = self.Hover
			if cell and (not last or last.X ~= cell.X or last.Z ~= cell.Z) then
				self.Hover = cell
				if self.Tool == "road" and self._mouseDown and self.RoadStart then
					self.RoadEnd = cell
				end
				self:_refresh()
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input, processed)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		local down = self._mouseDown
		self._mouseDown = nil
		if not down then
			return
		end
		if self.Tool == "road" then
			if self.RoadStart and self.RoadEnd and not processed then
				self:_sendRoad()
			end
			self.RoadStart, self.RoadEnd = nil, nil
			self:_refresh()
			return
		end
		if processed or (input.Position - down).Magnitude > 8 then
			return
		end
		local cell = self:_cellAt(input.Position)
		if cell then
			self.Hover = cell
			self:_execute()
		end
	end)
	UserInputService.TouchTapInWorld:Connect(function(position, processed)
		if processed or camera.Mode ~= "aerial" then
			return
		end
		local cell = self:_cellAt(position)
		if not cell then
			return
		end
		if self.Tool == "select" then
			self.Hover = cell
			self:_execute()
			return
		end
		if self.Tool == "road" then
			if not self.RoadStart or self.RoadEnd ~= self.RoadStart and self.Pending then
				self.RoadStart = cell
				self.RoadEnd = cell
			else
				self.RoadEnd = cell
			end
		end
		self.Hover = cell
		self.Pending = true
		self:_refresh()
	end)

	camera:OnModeChanged(function(mode)
		if mode ~= "aerial" then
			self:SetTool("select")
		end
	end)
	self.App.Mirror:On("Changed", function()
		self:_refresh()
	end)
	self.App.Mirror:On("Stats", function()
		if self.Tool ~= "select" then
			self:_refresh()
		end
	end)
end

function BuildController:_cellAt(screenPos)
	local point = self.App.Camera:ScreenToGround(screenPos)
	if not point then
		return nil
	end
	local x, z = GridMath.WorldToCell(Config.Game, point.X, point.Z)
	if not GridMath.InBounds(GRID, x, z) then
		return nil
	end
	return { X = x, Z = z }
end

function BuildController:SetTool(tool, buildType)
	if not self.App.IsMayor and tool ~= "select" then
		tool = "select"
	end
	self.Tool = tool
	self.BuildType = tool == "build" and buildType or nil
	self.RoadStart, self.RoadEnd = nil, nil
	self.Pending = false
	if self.Ghost then
		self.Ghost:Destroy()
		self.Ghost = nil
	end
	if self.BuildType then
		self.Ghost = BuildingModels.Create(self.BuildType, 1, { Ghost = true })
		self.Ghost.Parent = self.Folder
	end
	if tool ~= "select" and self.App.Hud then
		self.App.Hud:SelectBuilding(nil)
	end
	if not self.Hover then
		local focus = self.App.Camera.TargetFocus
		local x, z = GridMath.WorldToCell(Config.Game, focus.X, focus.Z)
		self.Hover = { X = x, Z = z }
	end
	self:_refresh()
	self:_notify()
end

function BuildController:Rotate()
	if self.Tool == "build" then
		self.Rot = (self.Rot + 1) % 4
		self:_refresh()
	end
end

function BuildController:Cancel()
	if self.Pending or self.RoadStart then
		self.Pending = false
		self.RoadStart, self.RoadEnd = nil, nil
		self:_refresh()
		self:_notify()
	else
		self:SetTool("select")
	end
end

function BuildController:Confirm()
	if self.Tool == "road" then
		if self.RoadStart and self.RoadEnd then
			self:_sendRoad()
		end
		self.RoadStart, self.RoadEnd = nil, nil
		self.Pending = false
		self:_refresh()
		return
	end
	self.Pending = false
	self:_execute()
end

-- ------------------------------------------------------------ ações
function BuildController:_request(action, payload)
	if self.Busy then
		return
	end
	self.Busy = true
	task.spawn(function()
		local ok, result = pcall(function()
			return Net.Function("CityRequest"):InvokeServer(action, payload)
		end)
		self.Busy = false
		local hud = self.App.Hud
		if not ok or type(result) ~= "table" then
			hud:Toast("Sem resposta do servidor", "bad")
		elseif result.Message and result.Message ~= "" then
			hud:Toast(result.Message, result.Ok and "good" or "bad")
		end
		self:_notify()
	end)
end

function BuildController:_execute()
	local cell = self.Hover
	if not cell then
		return
	end
	if self.Tool == "select" then
		local occupant = self.App.Mirror:GetOccupant(GridMath.Index(GRID, cell.X, cell.Z))
		local building = occupant and self.App.Mirror:GetBuilding(occupant)
		self.App.Hud:SelectBuilding(building and building.Id or nil)
	elseif self.Tool == "build" and self.BuildType then
		local def = DEFS[self.BuildType]
		local cx, cz = GridMath.OriginFromHover(def.Size, self.Rot, cell.X, cell.Z)
		self:_request("place", { Type = self.BuildType, CX = cx, CZ = cz, Rot = self.Rot })
	elseif self.Tool == "demolish" then
		self:_request("demolish", { CX = cell.X, CZ = cell.Z })
	end
end

function BuildController:_sendRoad()
	local a, b = self.RoadStart, self.RoadEnd
	self:_request("road", { AX = a.X, AZ = a.Z, BX = b.X, BZ = b.Z })
end

-- ------------------------------------------------------------ visual
function BuildController:_hideAll()
	self.Plate.Parent = nil
	for _, p in ipairs(self.RoadPool) do
		p.Parent = nil
	end
	for _, l in ipairs(self.GridLines) do
		l.Parent = nil
	end
	if self.Ghost then
		self.Ghost.Parent = nil
	end
end

function BuildController:_showGrid(cell)
	local radius = Config.Client.GridOverlayRadius
	local cx, cz = GridMath.CellCenter(Config.Game, cell.X, cell.Z)
	local n = 0
	for i = -radius, radius + 1 do
		local offset = (i - 0.5) * CELL
		n += 1
		local vertical = self.GridLines[n]
		vertical.CFrame = CFrame.new(cx + offset, TOP + 0.05, cz)
		vertical.Parent = self.Folder
		n += 1
		local horizontal = self.GridLines[n]
		horizontal.CFrame = CFrame.new(cx, TOP + 0.05, cz + offset)
		horizontal.Parent = self.Folder
	end
end

function BuildController:_roadPlate(i)
	local p = self.RoadPool[i]
	if not p then
		p = newPlate(nil, VALID)
		self.RoadPool[i] = p
	end
	return p
end

function BuildController:_setStatus(text, valid)
	if self.Status.Text ~= text or self.Status.Valid ~= valid then
		self.Status = { Text = text, Valid = valid }
		self:_notify()
	end
end

function BuildController:_refresh()
	self:_hideAll()
	local mirror = self.App.Mirror
	local cell = self.Hover
	if self.Tool == "select" or not cell then
		self:_setStatus("", false)
		return
	end

	if self.Tool == "build" and self.BuildType then
		local def = DEFS[self.BuildType]
		local cx, cz = GridMath.OriginFromHover(def.Size, self.Rot, cell.X, cell.Z)
		local ok, reason = mirror:CanPlace(self.BuildType, cx, cz, self.Rot)
		if ok and mirror:GetBalance() < def.Cost then
			ok, reason = false, "Saldo insuficiente"
		end
		local w, d = GridMath.Footprint(def.Size, self.Rot)
		if GridMath.InBounds(GRID, cx, cz) and GridMath.InBounds(GRID, cx + w - 1, cz + d - 1) then
			local cf = BuildingModels.PlacementCFrame(self.BuildType, cx, cz, self.Rot)
			self.Plate.Size = Vector3.new(w * CELL, 0.2, d * CELL)
			self.Plate.CFrame = CFrame.new(cf.Position + Vector3.new(0, 0.15, 0))
			self.Plate.Color = ok and VALID or INVALID
			self.Plate.Parent = self.Folder
			if self.Ghost then
				self.Ghost:PivotTo(cf)
				self.Ghost.Parent = self.Folder
			end
		end
		self:_showGrid(cell)
		self:_setStatus(string.format("%s %s • %s%s", def.Icon, def.Name, Format.Money(def.Cost), ok and "" or (" • " .. reason)), ok)
	elseif self.Tool == "road" then
		self:_showGrid(cell)
		local a = self.RoadStart or cell
		local b = self.RoadEnd or cell
		local path = GridMath.RoadPath(a.X, a.Z, b.X, b.Z, Config.Game.MaxRoadSegment)
		local newCount, blocked = 0, false
		for i, c in ipairs(path) do
			local index = GridMath.Index(GRID, c[1], c[2])
			local occupant = mirror:GetOccupant(index)
			local p = self:_roadPlate(i)
			local wx, wz = GridMath.CellCenter(Config.Game, c[1], c[2])
			p.Size = Vector3.new(CELL, 0.2, CELL)
			p.CFrame = CFrame.new(wx, TOP + 0.25, wz)
			if occupant == nil then
				p.Color = VALID
				newCount += 1
			elseif occupant == mirror.ROAD then
				p.Color = EXISTING
			else
				p.Color = INVALID
				blocked = true
			end
			p.Parent = self.Folder
		end
		local cost = newCount * DEFS.Road.Cost
		local ok = not blocked and newCount > 0 and mirror:GetBalance() >= cost
		local hint = self.RoadStart and "" or (UserInputService.TouchEnabled and " • toque início e fim" or " • arraste para traçar")
		local reason = blocked and " • bloqueado" or (mirror:GetBalance() < cost and " • saldo insuficiente" or "")
		self:_setStatus(string.format("%s Estrada • %d trecho(s) • %s%s%s", DEFS.Road.Icon, newCount, Format.Money(cost), reason, hint), ok)
	elseif self.Tool == "demolish" then
		local index = GridMath.Index(GRID, cell.X, cell.Z)
		local occupant = mirror:GetOccupant(index)
		if occupant == mirror.ROAD then
			local wx, wz = GridMath.CellCenter(Config.Game, cell.X, cell.Z)
			self.Plate.Size = Vector3.new(CELL, 0.2, CELL)
			self.Plate.CFrame = CFrame.new(wx, TOP + 0.3, wz)
			local protected = mirror.Protected[index]
			self.Plate.Color = protected and EXISTING or INVALID
			self.Plate.Parent = self.Folder
			self:_setStatus(protected and "Estrada de acesso (não removível)" or "🧨 Demolir estrada", not protected)
		elseif occupant then
			local b = mirror:GetBuilding(occupant)
			local def = b and DEFS[b.Type]
			if def then
				local w, d = GridMath.Footprint(def.Size, b.Rot)
				local cf = BuildingModels.PlacementCFrame(b.Type, b.CX, b.CZ, b.Rot)
				self.Plate.Size = Vector3.new(w * CELL, 0.2, d * CELL)
				self.Plate.CFrame = CFrame.new(cf.Position + Vector3.new(0, 0.3, 0))
				self.Plate.Color = def.Demolishable and INVALID or EXISTING
				self.Plate.Parent = self.Folder
				local refund = math.floor(def.Cost * Config.Game.DemolishRefund)
				self:_setStatus(def.Demolishable and string.format("🧨 Demolir %s (+%s)", def.Name, Format.Money(refund)) or ("Não é possível demolir: " .. def.Name), def.Demolishable)
			end
		else
			self:_setStatus("🧨 Escolha o que demolir", false)
		end
	end
end

return BuildController
