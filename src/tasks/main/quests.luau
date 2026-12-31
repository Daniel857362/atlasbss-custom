const Types = require("@s/types")
const Manager = require("@s/core/manager")
const State = require("@s/state")

const Config = require("@s/core/config")
const StateConfig = Config.State

const Quests = require("@s/features/quests")
const StateQuests = Quests.State
const QuestTasks = StateQuests.Tasks

const Field = require("@s/movement/field")
const FieldNames = Field.FieldNames

const FieldAvailable = require("@s/features/field_available")
const PetalFields = require("@s/utils/constants/petal_fields")

const field_fallbacks: { [string]: { string }? } = {
	["Stump Field"] = { "Pine Tree Forest", "Bamboo Field" },
	["Coconut Field"] = { "Spider Field" },
}

const function find_available(list: { string }?): string?
	if list then
		for _, field in list do
			if FieldAvailable(field) then
				return field
			end
		end
	end

	return nil
end

const function get_best_field(color: string): string?
	local field: string
	local list: { string }

	if color == "Blue" then
		field, list = StateConfig.quest_best_blue_field, Field.ListBlue()
	elseif color == "Red" then
		field, list = StateConfig.quest_best_red_field, Field.ListRed()
	elseif color == "White" then
		field, list = StateConfig.quest_best_white_field, Field.ListWhite()
	else
		return nil
	end

	if not FieldNames[field] then
		field = list[#list]
	end

	if not field then
		return nil
	end

	return if FieldAvailable(field) then field else find_available(field_fallbacks[field])
end

const function get_quest_field(quest: Types.QuestData): string?
	const field = quest.Field
	if field then
		return if FieldAvailable(field) then field else nil
	end

	const color = quest.Color
	if not color then
		return nil
	end

	if quest.Type ~= "Petals" then
		return get_best_field(color)
	end

	return if color == "Any" then StateConfig.field else find_available(PetalFields[color])
end

const function get_target(quest: Types.QuestData): string
	if quest.Type == "Duped" then
		return "duped tokens"
	elseif quest.Type == "Goo" then
		return "goo"
	end

	const name = if quest.Type == "Petals" then "Bloom Petals" else "pollen"
	return if quest.Color then `{string.lower(quest.Color)} {name}` else name
end

local Items = require("@s/listeners/state").Items
-- Shared with the offline tests. No worker or delayed callbacks.
local nextScan, target, targetField = 0, nil, nil
local function resetPriority()
	nextScan, target, targetField = 0, nil, nil
end

local function matchesColor(color, actual)
	return not color or color == "Any" or
		(type(actual) == "string" and string.lower(actual) == string.lower(color))
end

local function matchesBloom(color, petals)
	if not color or color == "Any" then return true end
	for _, value in ipairs(petals or {}) do
		if matchesColor(color, value) then return true end
	end
	return false
end

local function scanTarget(list, now)
	local blooms = {}
	for _, bloom in pairs(Items.Bloom) do
		local name = bloom.Field or (bloom.Position and Field.Find(bloom.Position))
		if name and FieldAvailable(name) then
			blooms[name] = blooms[name] or {}
			table.insert(blooms[name], bloom)
		end
	end
	for _, quest in ipairs(list) do
		if quest.Type == "Petals" then
			local best, score = nil, 0
			for name, allowed in pairs(FieldNames) do
				if allowed and (not quest.Field or quest.Field == name) and FieldAvailable(name) then
					local bucket = Items.Field[name]
					local rank = 0
					for _, petal in pairs(bucket and bucket.Petal or {}) do
						if petal.End and petal.End > now and matchesColor(quest.Color, petal.Color) then
							rank = 2
							break
						end
					end
					if rank == 0 then
						for _, bloom in ipairs(blooms[name] or {}) do
							if matchesBloom(quest.Color, bloom.Petals) then
								rank = 1
								break
							end
						end
					end
					if rank > 0 then
						if name == targetField then rank = rank + 0.5 end
						if name == StateConfig.field then rank = rank + 0.25 end
						if rank > score or (rank == score and best and name < best) then
							best, score = name, rank
						end
					end
				end
			end
			if best then return quest, best end
		end
	end
	return nil, nil
end

local function priorityChoice(list, now)
	if not (StateConfig.quest_enabled and StateConfig.quest_petals and StateConfig.quest_petal_priority) then
		resetPriority()
		return nil, nil, false
	end
	if now < nextScan and target then
		if targetField and FieldAvailable(targetField) then
			for _, q in ipairs(list) do
				if q.Type == "Petals" and q.Title == target.Title and q.NPC == target.NPC
					and q.Description == target.Description and q.Color == target.Color and q.Field == target.Field then
					return q, targetField, true
				end
			end
		end
		resetPriority()
	end
	if now >= nextScan then
		local chosen, field = scanTarget(list, now)
		target = if chosen then table.clone(chosen) else nil
		targetField = field
		nextScan = now + 10
		return chosen, field, true
	end
	return nil, nil, true
end
-- End priority selector


Manager.Add("quests", function(context)
	Quests.Refresh()
	table.clear(QuestTasks)

	local chosen, destination, enabled = priorityChoice(StateQuests.List, os.clock())
	local options = chosen and { chosen } or StateQuests.List
	for _, candidate in options do
		if enabled and candidate.Type == "Petals" and not chosen then
			continue
		end
		local quest = candidate
		local field = destination or get_quest_field(candidate)
		if not field then
			continue
		end

		if field ~= State.FieldName then
			Field.Set(field, true, true)
		end

		if quest.Type == "Duped" then
			QuestTasks.DupedTokens = true
		elseif quest.Type == "Petals" then
			QuestTasks.Petals = true
			QuestTasks.PetalColor = quest.Color
			QuestTasks.Blooms = enabled or StateConfig.quest_near_blooms or nil
			if enabled then
				QuestTasks.MatchBloom = matchesBloom
				Manager.EnabledTasks.blooms = next(Items.Bloom) ~= nil
			end
		elseif quest.Type == "Goo" and StateConfig.quest_goo_method == "Gumdrops" then
			context.Gumdrops = true
			Manager.EnabledTasks.materials = true
		end

		StateQuests.Current = quest
		context.ActiveQuest = quest
		context.QuestGoal = get_target(quest)
		const console = assert(State.Console)
		console.Status(true, `Auto Quest: Collecting {get_target(quest)} in {field} ({quest.Title})`)
		return "farm"
	end

	StateQuests.Current = nil
	return true
end)

const FlowersToggle = require("@s/listeners/events/flowers")
Config.OnChange("quest_ants", FlowersToggle)
FlowersToggle()

const BloomsToggle = require("@s/listeners/hooks/blooms")
Config.OnChange("quest_near_blooms", BloomsToggle)
BloomsToggle()

const PuffshroomsToggle = require("@s/listeners/events/puffshrooms")
Config.OnChange("quest_puffs", PuffshroomsToggle)
PuffshroomsToggle()

const function refresh()
	resetPriority()
	BloomsToggle()
	Quests.Reset()
	Manager.Cancel("quests", StateConfig.quest_enabled, State.Task1, "Cancelled", true)
end

for _, name in
	{
		"quest_first_bear",
		"quest_bear_priority",
		"quest_bounces",
		"quest_best_blue_field",
		"quest_best_red_field",
		"quest_best_white_field",
		"quest_goo_method",
		"quest_xmas",
		"quest_xmas_prio",
		"quest_pollen",
		"quest_goo",
		"quest_petals",
		"quest_petal_priority",
	}
do
	Config.OnChange(name, refresh)
end

Config.OnChange("quest_enabled", function()
	refresh()
	PuffshroomsToggle()
end)

-- A manually selected regular field remains a tie-break preference.
-- Do not overwrite the existing field change handler.
Config.Subscribe("field", resetPriority)

refresh()
return nil
