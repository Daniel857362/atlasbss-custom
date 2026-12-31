-- Selection policies are deliberately separate from side effects.
-- Adapter method names originate in Atlas upstream PR #46 (AGPL-3.0).
local M = {}

local function eligible(file, definitions)
	if type(file) ~= "table" or type(file.GetTypeName) ~= "function" or type(file.IsPlaced) ~= "function" then
		return nil
	end
	local name = file:GetTypeName()
	local def = if type(name) == "string" then definitions[name] else nil
	if
		not def
		or def.CosmeticType ~= "Sticker"
		or def.Test
		or def.System
		or def.HiddenFromIndex
		or string.find(name, "Star Sign", 1, true)
		or file:IsPlaced() ~= false
	then
		return nil
	end
	return name, def
end

function M.StackChoice(data, settings, api)
	if
		not data
		or not data.Stickers
		or not data.Stickers.Stack
		or type(data.Eggs) ~= "table"
		or not api.stack.IsOffCooldown(data)
		or api.machine.IsAnimating()
	then
		return nil
	end
	local files = api.stack.GetDonatableStickerFiles(data)
	if type(files) ~= "table" then
		return nil
	end
	local selected = settings.stacker_stickers
	local best, bestName
	if type(selected) == "table" then
		for _, file in files do
			local name, def = eligible(file, api.definitions)
			if name and selected[name] == true and def.StackBuffDesc and (not bestName or name < bestName) then
				best, bestName = file, name
			end
		end
	end
	if best then
		return best, bestName
	end
	if settings.stacker_tickets == true and (tonumber(data.Eggs.Ticket) or 0) >= 25 then
		return "Tickets", "25 Tickets"
	end
	return nil
end

function M.Key(raw)
	if type(raw) ~= "table" or type(raw[1]) ~= "number" or type(raw[2]) ~= "number" then
		return nil
	end
	return string.format("%.0f:%.0f:%.0f", raw[1], raw[2], tonumber(raw.CreationTime) or 0)
end

function M.Count(data, key)
	local book = data and data.Stickers and data.Stickers.Book
	if type(book) ~= "table" then
		return nil
	end
	local n = 0
	for _, raw in book do
		if M.Key(raw) == key then
			n += 1
		end
	end
	return n
end

function M.DiscardChoice(data, settings, api)
	local selected = settings.discard_stickers
	local book = data and data.Stickers and data.Stickers.Book
	if type(selected) ~= "table" or type(book) ~= "table" then
		return nil
	end
	local reserved = settings.stacker_stickers
	local chosen, bestName, key
	for _, raw in book do
		local id = M.Key(raw)
		if not id then
			continue
		end
		local file = api.file.FromData(raw)
		local name = eligible(file, api.definitions)
		if
			name
			and selected[name] == true
			and not (type(reserved) == "table" and reserved[name] == true)
			and (not key or id < key)
		then
			chosen, bestName, key = file, name, id
		end
	end
	return chosen, bestName, key
end

function M.StackTimestamp(data)
	local stack = data and data.Stickers and data.Stickers.Stack
	return stack and tonumber(stack.LastActivateTime) or 0
end

function M.Confirmed(pending, data)
	if pending.kind == "stacker" then
		return M.StackTimestamp(data) > pending.before
	end
	local count = M.Count(data, pending.key)
	return count ~= nil and count < pending.before
end

return M
