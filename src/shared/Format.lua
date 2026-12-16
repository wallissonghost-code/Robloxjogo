-- Formatação de números no padrão brasileiro.

local Format = {}

local function groupThousands(int)
	local s = tostring(int)
	local out = ""
	while #s > 3 do
		out = "." .. string.sub(s, -3) .. out
		s = string.sub(s, 1, -4)
	end
	return s .. out
end

function Format.Number(n)
	n = math.floor((n or 0) + 0.5)
	if n < 0 then
		return "-" .. groupThousands(-n)
	end
	return groupThousands(n)
end

function Format.Money(n)
	n = math.floor((n or 0) + 0.5)
	if n < 0 then
		return "-$" .. groupThousands(-n)
	end
	return "$" .. groupThousands(n)
end

-- Versão curta para espaços pequenos: $1,2 mil / $3,4 mi
function Format.MoneyShort(n)
	n = n or 0
	local abs = math.abs(n)
	local sign = n < 0 and "-" or ""
	if abs >= 1000000 then
		return sign .. "$" .. string.gsub(string.format("%.1f", abs / 1000000), "%.", ",") .. " mi"
	elseif abs >= 10000 then
		return sign .. "$" .. string.gsub(string.format("%.1f", abs / 1000), "%.", ",") .. " mil"
	end
	return Format.Money(n)
end

function Format.Percent(ratio)
	return tostring(math.floor((ratio or 0) * 100 + 0.5)) .. "%"
end

return Format
