-- 950 -> "950", 1500 -> "1,5 mil", 1200000 -> "1,2 mi" (arredonda para baixo).
return function(n: number): string
	local function short(value: number, suffix: string): string
		local tenths = math.floor(value * 10 + 1e-6)
		local whole, rest = tenths // 10, tenths % 10
		return if rest == 0 then `{whole} {suffix}` else `{whole},{rest} {suffix}`
	end
	if n >= 1e9 then
		return short(n / 1e9, "bi")
	elseif n >= 1e6 then
		return short(n / 1e6, "mi")
	elseif n >= 1000 then
		return short(n / 1000, "mil")
	end
	return tostring(math.floor(n))
end
