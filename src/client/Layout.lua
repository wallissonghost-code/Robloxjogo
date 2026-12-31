-- Calcula onde cada parte da interface fica, só com números (testável fora do Roblox).
-- jump: retângulo do botão de pulo nativo, quando existe (celular e tablet).
local Layout = {}

export type Rect = { x: number, y: number, w: number, h: number }
export type Result = {
	slot: number,
	gap: number,
	pad: number,
	split: number, -- espaço extra antes do botão da mochila
	hotbar: Rect,
	fish: Rect,
	cancel: Rect,
	panel: Rect,
}

local function overlaps(a: Rect, b: Rect, margin: number): boolean
	return a.x < b.x + b.w + margin and b.x < a.x + a.w + margin and a.y < b.y + b.h + margin and b.y < a.y + a.h + margin
end
Layout.overlaps = overlaps

function Layout.compute(w: number, h: number, jump: Rect?): Result
	local short = math.min(w, h)
	local tablet = jump ~= nil and short >= 600
	local gap, pad, split = 6, 6, 8

	local slot = if tablet then 56 elseif jump then 46 else math.floor(math.clamp(h * 0.052, 48, 72))
	local function widthFor(size: number): number
		return size * 6 + gap * 5 + split + pad * 2
	end
	while slot > 34 and widthFor(slot) > w - 16 do
		slot -= 1
	end

	local barW, barH = widthFor(slot), slot + pad * 2
	local hotbar = { x = math.floor((w - barW) / 2), y = h - barH - (if jump then 6 else 12), w = barW, h = barH }
	local raised = false
	if jump and w > h and overlaps(hotbar, jump, 8) then -- deitado e apertado: desliza para a esquerda
		hotbar.x = math.floor(math.max(8, jump.x - 8 - barW))
	end
	if jump and overlaps(hotbar, jump, 7) then -- em pé: sobe para cima do botão de pulo
		hotbar.y = math.floor(jump.y - 10 - barH)
		raised = true
	end

	local size = if tablet then 68 elseif jump then 58 else slot + 6
	local fish = { x = 0, y = 0, w = size, h = size }
	if jump and not raised then
		fish.x = math.floor(jump.x + jump.w / 2 - size / 2)
		fish.y = math.floor(jump.y - 14 - size)
	elseif jump then
		fish.x = math.floor(jump.x + jump.w / 2 - size / 2)
		fish.y = hotbar.y - 12 - size
	else
		fish.x = math.floor((w - size) / 2)
		fish.y = hotbar.y - 14 - size
	end
	fish.x = math.min(fish.x, w - size - 8)

	local small = if tablet then 48 else 42
	local cancel = { x = fish.x - 12 - small, y = math.floor(fish.y + (size - small) / 2), w = small, h = small }

	-- a janela fica acima da hotbar e, em tela deitada, à esquerda do botão de pulo
	local right = if jump and not raised then jump.x - 8 else w - 8
	local panelW = math.min(620, right - 8)
	local panelBottom = hotbar.y - 8
	local panel = { x = math.floor(math.min((w - panelW) / 2, right - panelW)), y = 0, w = panelW, h = 0 }
	panel.h = math.min(460, panelBottom - 4)
	panel.y = math.floor(math.max(4, (panelBottom - panel.h) / 2))

	return { slot = slot, gap = gap, pad = pad, split = split, hotbar = hotbar, fish = fish, cancel = cancel, panel = panel }
end

return Layout
