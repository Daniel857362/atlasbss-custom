local dict = require("@s/library/ru")
local L = {}
local function word(s)
	if dict[s] then
		return dict[s]
	end
	local cap = s:sub(1, 1):upper() .. s:sub(2)
	if dict[cap] then
		return dict[cap]
	end
	local position = s:match("^Field (%d+)$")
	if position then
		return "Поле " .. position
	end
	local count = s:match("^(%d+) result%(s%) across the menu$")
	if count then
		return "Найдено: " .. count
	end
	local shown, total = s:match("^(%d+) of (%d+) result%(s%)$")
	if shown then
		return "Показано " .. shown .. " из " .. total
	end
	local time, zone = s:match("^(.+) left %((.+)%)$")
	if time then
		return "осталось " .. time .. " (" .. (dict[zone] or zone) .. ")"
	end
	local pct, area = s:match("^([%d%.]+%%) %((.+)%)$")
	if pct then
		return pct .. " (" .. (dict[area] or area) .. ")"
	end
	local round, target = s:match("^round (%d+) / (.+)$")
	if round then
		return "Раунд " .. round .. " / " .. (dict[target] or target)
	end
	local num = s:match("^Cycle (%d+)$")
	if num then
		return "Цикл " .. num
	end
	local n = s:match("^Farm (.+) Nectar$")
	if n then
		return (dict[n] or n) .. " нектар"
	end
	local color = s:match("^(%a+) Bloom Petals$")
	if color then
		return "Лепестки • " .. (dict[color:gsub("^%l", string.upper)] or color)
	end
	local field = s:match("^Farming (.+)$")
	if field then
		return "Фарм: " .. (dict[field] or field)
	end
	local mob = s:match("^(.+) next$")
	if mob then
		return dict[mob] or mob
	end
	local t = s:match("^Editing (.+) preset$")
	if t then
		return "Набор: " .. (dict[t] or t)
	end
	local x = s:match("^(.+) Amulet %(Manual%)$")
	if x then
		return "Амулет: " .. (dict[x] or x) .. " (вручную)"
	end
	local a, b = s:match("^(.-) / (.+)$")
	if a then
		return (dict[a] or a) .. " / " .. (dict[b] or b)
	end
	return s
end
function L.ru(raw)
	if dict[raw] then
		return dict[raw]
	end
	local prefix, s, tail = raw:match("^(%s*)(.-)(%s*)$")
	local check = s:match("^✓%s*") or s:match("^☐%s*")
	if check then
		prefix ..= check
		s = s:sub(#check + 1)
	end
	if dict[s] then
		return prefix .. dict[s] .. tail
	end
	local key, v = s:match("^(.-): (.*)$")
	if key then
		local k = word(key)
		if key == "Quest" or key == "Loaded config" or key == "Autoload profile" or key == "Follow Player" then
			return prefix .. k .. ": " .. v .. tail
		end
		return prefix .. k .. ": " .. word(v) .. tail
	end
	local time, status = s:match("^(%d+:%d+:%d+ • )(.*)$")
	if time then
		return prefix .. time .. word(status) .. tail
	end
	return prefix .. word(s) .. tail
end
function L.lower(text)
	return (
		string.lower(text):gsub(utf8.charpattern, function(ch)
			local cp = utf8.codepoint(ch)
			if cp >= 1040 and cp <= 1071 then
				return utf8.char(cp + 32)
			end
			return if cp == 1025 then "ё" else ch
		end)
	)
end
function L.bind(screen, config)
	local records = {}
	local added, removed
	local function resize(obj, r, translated)
		if not r.button then
			return
		end
		if not translated then
			obj.Size = r.size
			return
		end
		local size = r.size
		if size.X.Scale == 0 and size.X.Offset >= 40 then
			local width = game:GetService("TextService")
				:GetTextSize(obj.Text, obj.TextSize, obj.Font, Vector2.new(295, 0)).X
			obj.Size = UDim2.new(0, math.max(size.X.Offset, math.min(305, width + 15)), size.Y.Scale, size.Y.Offset)
		end
	end
	local function release(obj)
		local r = records[obj]
		if not r then
			return
		end
		records[obj] = nil
		r.conn:Disconnect()
		resize(obj, r, false)
		if obj[r.key] == r.translated then
			obj[r.key] = r.source
		end
	end
	local function watch(obj)
		if records[obj] or obj:GetAttribute("AtlasLiteral") then
			return
		end
		local key
		if obj:IsA("TextButton") or obj:IsA("TextLabel") then
			key = "Text"
		elseif obj:IsA("TextBox") then
			key = "PlaceholderText"
		else
			return
		end
		local r = { key = key, button = obj:IsA("TextButton"), size = obj.Size }
		records[obj] = r
		local function update()
			if records[obj] ~= r then
				return
			end
			local source = obj[key]
			if source == r.translated then
				return
			end
			r.source = source
			r.translated = L.ru(source)
			if r.translated ~= source then
				obj[key] = r.translated
				resize(obj, r, true)
			end
		end
		r.conn = obj:GetPropertyChangedSignal(key):Connect(update)
		update()
	end
	local function toggle()
		if config.State.ui_language == "Русский" then
			if added then
				return
			end
			added = screen.DescendantAdded:Connect(watch)
			removed = screen.DescendantRemoving:Connect(release)
			for _, obj in screen:GetDescendants() do
				watch(obj)
			end
		elseif added then
			added:Disconnect()
			removed:Disconnect()
			added = nil
			for obj in records do
				release(obj)
			end
		end
	end
	local stop = config.Subscribe("ui_language", toggle)
	screen.Destroying:Once(function()
		stop()
		if added then
			added:Disconnect()
			removed:Disconnect()
		end
		for _, r in records do
			r.conn:Disconnect()
		end
		table.clear(records)
	end)
	toggle()
end
return L
