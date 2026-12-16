-- Matemática da grade lógica (pura: sem APIs do Roblox; testável fora do Studio).
-- Células são (x, z) inteiros de 0 a GridSize-1. Índice = z * GridSize + x.
-- Rotação: 0..3 (múltiplos de 90°). Rotações ímpares trocam largura e profundidade.

local GridMath = {}

local NEIGHBORS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
GridMath.Neighbors = NEIGHBORS

function GridMath.Index(gridSize, x, z)
	return z * gridSize + x
end

function GridMath.Coords(gridSize, index)
	local z = index // gridSize
	return index - z * gridSize, z
end

function GridMath.InBounds(gridSize, x, z)
	return x >= 0 and z >= 0 and x < gridSize and z < gridSize
end

-- Centro de uma célula em coordenadas do mundo (o mapa é centrado na origem).
function GridMath.CellCenter(game, x, z)
	local half = game.MapSize / 2
	return -half + (x + 0.5) * game.CellSize, -half + (z + 0.5) * game.CellSize
end

function GridMath.WorldToCell(game, wx, wz)
	local half = game.MapSize / 2
	return math.floor((wx + half) / game.CellSize), math.floor((wz + half) / game.CellSize)
end

function GridMath.Footprint(size, rot)
	if rot % 2 == 1 then
		return size[2], size[1]
	end
	return size[1], size[2]
end

-- Origem (canto mínimo) para que a construção fique centrada na célula apontada.
function GridMath.OriginFromHover(size, rot, hx, hz)
	local w, d = GridMath.Footprint(size, rot)
	return hx - (w - 1) // 2, hz - (d - 1) // 2
end

-- Lista de índices ocupados, ou nil se sair do mapa.
function GridMath.FootprintCells(gridSize, size, cx, cz, rot)
	local w, d = GridMath.Footprint(size, rot)
	if not GridMath.InBounds(gridSize, cx, cz) or not GridMath.InBounds(gridSize, cx + w - 1, cz + d - 1) then
		return nil
	end
	local cells = {}
	for z = cz, cz + d - 1 do
		for x = cx, cx + w - 1 do
			table.insert(cells, z * gridSize + x)
		end
	end
	return cells
end

-- Centro do footprint no mundo.
function GridMath.FootprintCenter(game, size, cx, cz, rot)
	local w, d = GridMath.Footprint(size, rot)
	local half = game.MapSize / 2
	return -half + (cx + w / 2) * game.CellSize, -half + (cz + d / 2) * game.CellSize
end

-- Valida o posicionamento. isOccupied(index) -> boolean.
-- Retorna ok, motivo, células.
function GridMath.CanPlace(gridSize, size, cx, cz, rot, isOccupied)
	if type(cx) ~= "number" or type(cz) ~= "number" or cx ~= math.floor(cx) or cz ~= math.floor(cz) then
		return false, "Posição inválida", nil
	end
	if rot ~= 0 and rot ~= 1 and rot ~= 2 and rot ~= 3 then
		return false, "Rotação inválida", nil
	end
	local cells = GridMath.FootprintCells(gridSize, size, cx, cz, rot)
	if not cells then
		return false, "Fora do mapa", nil
	end
	for _, index in ipairs(cells) do
		if isOccupied(index) then
			return false, "Espaço ocupado", cells
		end
	end
	return true, nil, cells
end

-- Caminho de estrada em "L": primeiro no eixo de maior distância, depois no outro.
-- Retorna lista de { x, z } (inclui as duas pontas), limitada a maxLen células.
function GridMath.RoadPath(ax, az, bx, bz, maxLen)
	local path = {}
	local dx, dz = bx - ax, bz - az
	local sx = dx > 0 and 1 or (dx < 0 and -1 or 0)
	local sz = dz > 0 and 1 or (dz < 0 and -1 or 0)
	local x, z = ax, az
	table.insert(path, { x, z })
	local function stepX()
		while x ~= bx and #path < maxLen do
			x += sx
			table.insert(path, { x, z })
		end
	end
	local function stepZ()
		while z ~= bz and #path < maxLen do
			z += sz
			table.insert(path, { x, z })
		end
	end
	if math.abs(dx) >= math.abs(dz) then
		stepX()
		stepZ()
	else
		stepZ()
		stepX()
	end
	return path
end

-- Busca em largura sobre as estradas a partir das estradas de origem (acesso da cidade).
-- roads: { [index] = true }; sources: lista de índices. Retorna { [index] = true }.
function GridMath.ComputeRoadNetwork(gridSize, roads, sources)
	local connected = {}
	local queue = {}
	local head = 1
	for _, s in ipairs(sources) do
		if roads[s] and not connected[s] then
			connected[s] = true
			table.insert(queue, s)
		end
	end
	while head <= #queue do
		local current = queue[head]
		head += 1
		local x, z = GridMath.Coords(gridSize, current)
		for _, n in ipairs(NEIGHBORS) do
			local nx, nz = x + n[1], z + n[2]
			if GridMath.InBounds(gridSize, nx, nz) then
				local ni = nz * gridSize + nx
				if roads[ni] and not connected[ni] then
					connected[ni] = true
					table.insert(queue, ni)
				end
			end
		end
	end
	return connected
end

-- Uma construção está conectada se alguma célula vizinha ao seu footprint for estrada conectada.
function GridMath.TouchesRoad(gridSize, cells, connectedRoads)
	for _, index in ipairs(cells) do
		local x, z = GridMath.Coords(gridSize, index)
		for _, n in ipairs(NEIGHBORS) do
			local nx, nz = x + n[1], z + n[2]
			if GridMath.InBounds(gridSize, nx, nz) and connectedRoads[nz * gridSize + nx] then
				return true
			end
		end
	end
	return false
end

return GridMath
