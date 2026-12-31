-- Priority level is persisted separately from the legacy enabled/disabled map.
local Levels = {}
function Levels.key(name)
	return "priority_token_level_" .. string.lower(name):gsub("[^%w]+", "_")
end
function Levels.default(name)
	return if name == "Sticker" or name == "Token Link" then 10 else 5
end
function Levels.get(config, name)
	local value = name and config[Levels.key(name)]
	if type(value) ~= "number" or value ~= value or math.abs(value) == math.huge then
		return Levels.default(name)
	end
	return math.clamp(math.floor(value + 0.5), 1, 10)
end
function Levels.enabled(config, name, taskPriority)
	return name ~= nil and ((type(config.priority_tokens) == "table" and config.priority_tokens[name] == true)
		or (taskPriority and taskPriority[name] == true))
end
function Levels.rank(config, name, taskPriority)
	-- Explicit job token requests must remain above optional user loot.
	if name and taskPriority and taskPriority[name] then return 11 end
	return Levels.get(config, name)
end
function Levels.display(config, name)
	return if name == "Sticker" or name == "Token Link" or Levels.enabled(config, name) then Levels.get(config, name) else 0
end
-- Reclassify only present, unexpired observations, never resurrect a removed token.
function Levels.refresh(items, config, now)
	for id, token in items.TokensIdMap do
		if token.Name and token.PriorityBucket and token.NormalBucket and token.Bucket1[id] ~= nil and token.End > now then
			local selected = Levels.enabled(config, token.Name, items.TaskPrioTokens)
			local target = if selected then token.PriorityBucket else token.NormalBucket
			if target ~= token.Bucket1 then
				token.Bucket1[id] = nil
				target[id] = if selected then token.Pos else token.NormalValue
				token.Bucket1 = target
			end
		end
	end
end
return Levels