-- Pure: how every big number in the game is written. The letters are Miner's Haven's cash suffixes
-- (k, M, B, T, qd, Qn, sx, Sp, O, N, de ... NONONGNTL), with the game's own capital K, as far as a
-- number goes. What a player has rounds down and what they must pay rounds up (`up`), so rounding
-- never makes a price look affordable.
local Numbers = {}

-- SUFFIXES[i] stands for 1000^i
local SUFFIXES = string.split("K M B T qd Qn sx Sp O N "
	.. "de Ud DD tdD qdD QnD sxD SpD OcD NvD "
	.. "Vgn UVg DVg TVg qtV QnV SeV SPG OVG NVG "
	.. "TGN UTG DTG tsTG qtTG QnTG ssTG SpTG OcTG NoTG "
	.. "QdDR uQDR dQDR tQDR qdQDR QnQDR sxQDR SpQDR OQDDr NQDDr "
	.. "qQGNT uQGNT dQGNT tQGNT qdQGNT QnQGNT sxQGNT SpQGNT OQQGNT NQQGNT "
	.. "SXGNTL USXGNTL DSXGNTL TSXGNTL QTSXGNTL QNSXGNTL SXSXGNTL SPSXGNTL OSXGNTL NVSXGNTL "
	.. "SPTGNTL USPTGNTL DSPTGNTL TSPTGNTL QTSPTGNTL QNSPTGNTL SXSPTGNTL SPSPTGNTL OSPTGNTL NVSPTGNTL "
	.. "OTGNTL UOTGNTL DOTGNTL TOTGNTL QTOTGNTL QNOTGNTL SXOTGNTL SPOTGNTL OTOTGNTL NVOTGNTL "
	.. "NONGNTL UNONGNTL DNONGNTL TNONGNTL QTNONGNTL QNNONGNTL SXNONGNTL SPNONGNTL OTNONGNTL NONONGNTL "
	.. "CENT UNCENT", " ")
Numbers.Suffixes = SUFFIXES

local FULL = 1e6 -- from here `amount` cuts a number short
local LONG = 1e15 -- and `commas` does too: past this the figures cannot be read, or trusted

local function group(text: string): string
	local count
	repeat
		text, count = string.gsub(text, "^(-?%d+)(%d%d%d)", "%1,%2")
	until count == 0
	return text
end

-- `value` to so many places, rounded one way, with no trailing zeros; the hair keeps 2.3 from reading 2.2
local function places(value: number, count: number, up: boolean): number
	local step = 10 ^ count
	local scaled = value * step
	local hair = scaled * 1e-12
	return (if up then math.ceil(scaled - hair) else math.floor(scaled + hair)) / step
end

-- n in the biggest unit that fits it, with `count(value)` places; nil below 1,000
local function cut(n: number, up: boolean, count: (number) -> number): string?
	if n < 1000 then
		return nil
	end
	if n == math.huge then
		return "MAX"
	end
	local index = math.min(math.floor(math.log10(n) / 3), #SUFFIXES)
	local value = n / 10 ^ (index * 3)
	if value < 1 then -- log10 rounded up into the next unit
		index, value = index - 1, value * 1000
	end
	local shown = places(value, count(value), up)
	if shown >= 1000 and index < #SUFFIXES then -- 999.96K is 1M
		index, shown = index + 1, shown / 1000
	end
	return (string.gsub(string.gsub(string.format("%.2f", shown), "0+$", ""), "%.$", "")) .. SUFFIXES[index]
end

local function one(): number
	return 1
end

local function fine(value: number): number
	return if value < 100 then 2 else 1
end

local function narrow(value: number): number
	return if value < 100 then 1 else 0
end

local function whole(n: number, up: boolean): number
	return if up then math.ceil(n - 1e-6) else math.floor(n + 1e-6)
end

-- every figure, with commas: 12,345,678
function Numbers.commas(n: number): string
	if math.abs(n) >= LONG then
		return Numbers.amount(n)
	end
	return group(string.format("%.0f", math.floor(n + 0.5)))
end

-- coins where there is room: 999,999 written out, then 1M, 12.34M, 340.1qd
function Numbers.amount(n: number, up: boolean?): string
	if n < 0 then
		return "-" .. Numbers.amount(-n, up)
	end
	n = whole(n, up == true)
	return if n < FULL then group(string.format("%.0f", n)) else cut(n, up == true, fine) :: string
end

-- coins where there is little room: cut from 1,000, one place: 2.6K, 85.3M
function Numbers.short(n: number, up: boolean?): string
	n = whole(n, up == true)
	return cut(n, up == true, one) or string.format("%.0f", n)
end

-- and on a small plate, no place past 100: 2.5M, 341M
function Numbers.plate(n: number, up: boolean?): string
	n = whole(n, up == true)
	return cut(n, up == true, narrow) or string.format("%.0f", n)
end

return Numbers
