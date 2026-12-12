--[[
	Format
	Number / time formatting shared by client and server messages.
]]

local Format = {}

-- 1234567 -> "1,234,567"
function Format.Commas(n: number): string
	n = math.floor(n or 0)
	local negative = n < 0
	local s = tostring(math.abs(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return (negative and "-" or "") .. out
end

-- 1234567 -> "1.23M"
function Format.Short(n: number): string
	n = math.floor(n or 0)
	local a = math.abs(n)
	local sign = n < 0 and "-" or ""
	if a >= 1e9 then
		return sign .. string.format("%.2fB", a / 1e9):gsub("%.?0+B$", "B")
	elseif a >= 1e6 then
		return sign .. string.format("%.2fM", a / 1e6):gsub("%.?0+M$", "M")
	elseif a >= 1e4 then
		return sign .. string.format("%.1fK", a / 1e3):gsub("%.0K$", "K")
	end
	return sign .. Format.Commas(a)
end

function Format.Time(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local h = seconds // 3600
	local m = (seconds % 3600) // 60
	local s = seconds % 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, s)
	end
	return string.format("%d:%02d", m, s)
end

function Format.Ordinal(n: number): string
	local suffix = "th"
	local mod100 = n % 100
	if mod100 < 11 or mod100 > 13 then
		local mod10 = n % 10
		if mod10 == 1 then
			suffix = "st"
		elseif mod10 == 2 then
			suffix = "nd"
		elseif mod10 == 3 then
			suffix = "rd"
		end
	end
	return tostring(n) .. suffix
end

return Format
