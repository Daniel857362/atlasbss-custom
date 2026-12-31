local function id(n)
	return string.format("%.0f", n)
end
return function(definitions)
	local seenStickers, seenEquips = {}, {}
	local stickers, equips = 0, 0
	local haveStickers, haveEquips = false, false
	local completed = {}
	local function finish(names)
		if type(names) ~= "table" then
			return
		end
		for _, name in ipairs(names) do
			local quest = definitions[name]
			local npc = quest and quest.NPC
			if type(npc) ~= "string" then
				npc = tostring(name)
			end
			completed[npc] = (completed[npc] or 0) + 1
		end
	end
	local function sample(data, files)
		local book = data.Stickers
		if book and book.Book and book.Inbox then
			for _, list in { book.Book, book.Inbox } do
				for _, v in list do
					if type(v) == "table" and type(v[1]) == "number" and type(v[2]) == "number" then
						local k = id(v[1]) .. ":" .. id(v[2]) .. ":" .. id(v.CreationTime or 0)
						if not seenStickers[k] then
							seenStickers[k] = true
							if haveStickers then
								stickers += 1
							end
						end
					end
				end
			end
			haveStickers = true
		end
		if type(files) == "table" then
			for _, file in files do
				local ids = file.IDs
				if ids and ids[1] and ids[2] and ids[3] then
					local k = id(ids[1]) .. ":" .. id(ids[2]) .. ":" .. id(ids[3]) .. ":" .. id(ids[4] or 0)
					if not seenEquips[k] then
						seenEquips[k] = true
						if haveEquips then
							equips += 1
						end
					end
				end
			end
			haveEquips = true
		end
	end
	local function snapshot()
		local lines = {}
		local total = 0
		for npc, n in completed do
			table.insert(lines, npc .. ": " .. n)
			total += n
		end
		table.sort(lines)
		table.insert(lines, 1, "Total: " .. total)
		return {
			quests = table.concat(lines, "\n"),
			stickers = if haveStickers then tostring(stickers) else nil,
			beequips = if haveEquips then tostring(equips) else nil,
		}
	end
	return { finish = finish, sample = sample, snapshot = snapshot }
end
