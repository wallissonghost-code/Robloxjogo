-- GridService: ocupação autoritativa da grade lógica (256 x 256 células de 8 studs).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local GridMath = require(Shared:WaitForChild("Sim"):WaitForChild("GridMath"))

local GridService = {
	Name = "GridService",
	Implemented = true,
	Size = Config.Game.GridSize,
	ROAD = "road",
}

function GridService:Init(registry)
	self.R = registry
	self.Cells = {} -- índice -> id da construção ou "road"
end

function GridService:GetOccupant(index)
	return self.Cells[index]
end

function GridService:IsOccupied(index)
	return self.Cells[index] ~= nil
end

function GridService:Occupy(cells, owner)
	for _, index in ipairs(cells) do
		self.Cells[index] = owner
	end
end

function GridService:Release(cells, owner)
	for _, index in ipairs(cells) do
		if self.Cells[index] == owner then
			self.Cells[index] = nil
		end
	end
end

function GridService:Clear()
	table.clear(self.Cells)
end

function GridService:CanPlace(typeId, cx, cz, rot)
	local def = Config.Buildings.Types[typeId]
	if not def then
		return false, "Tipo inválido", nil
	end
	return GridMath.CanPlace(self.Size, def.Size, cx, cz, rot, function(index)
		return self.Cells[index] ~= nil
	end)
end

return GridService
