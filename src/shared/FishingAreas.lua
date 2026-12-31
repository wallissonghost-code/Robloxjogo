-- Descobre se um personagem pode pescar onde está. O cliente usa para mostrar o
-- botão; o servidor usa a mesma regra para autorizar.
local CollectionService = game:GetService("CollectionService")

local Config = require(script.Parent.Config)

local FishingAreas = { TAG = "AreaDePesca" }

export type Area = { center: Vector3, radius: number, surfaceY: number }

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Área de pesca ao alcance dessa posição (margem ou píer), ou nil.
function FishingAreas.find(position: Vector3): Area?
	local best: Area? = nil
	local bestDistance = Config.SHORE_RANGE
	for _, zone in CollectionService:GetTagged(FishingAreas.TAG) do
		if zone:IsA("BasePart") and zone:IsDescendantOf(workspace) then
			-- cilindro em pé: o eixo X é a altura
			local radius, surfaceY = zone.Size.Y / 2, zone.Position.Y + zone.Size.X / 2
			local distance = flat(position - zone.Position).Magnitude - radius
			local above = position.Y - surfaceY
			if distance <= bestDistance and above >= Config.MIN_ABOVE_WATER and above <= Config.MAX_ABOVE_WATER then
				best = { center = zone.Position, radius = radius, surfaceY = surfaceY }
				bestDistance = distance
			end
		end
	end
	return best
end

-- Área em que o personagem pode começar a pescar agora, ou nil.
function FishingAreas.forCharacter(character: Model?): Area?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or humanoid.Sit or not root or not root:IsA("BasePart") then
		return nil
	end
	return FishingAreas.find(root.Position)
end

-- Ponto da água onde a boia cai.
function FishingAreas.castSpot(area: Area, root: BasePart): Vector3
	local limit = area.radius - 6
	local look = flat(root.CFrame.LookVector)
	look = if look.Magnitude > 0.05 then look.Unit else Vector3.new(0, 0, -1)
	local offset = flat(root.Position) + look * 20 - flat(area.center)
	if offset.Magnitude > limit then
		offset = offset.Unit * limit
	end
	return Vector3.new(area.center.X + offset.X, area.surfaceY + 0.2, area.center.Z + offset.Z)
end

return FishingAreas
