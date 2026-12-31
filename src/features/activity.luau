local names = {
	set_field = "Farming",
	quests = "Quest",
	quests_priority = "Quest action",
	claim_quests = "Quest dialogue",
	planter_field = "Planter farming",
	planters = "Planter care",
	stump_snail = "Train Stump Snail",
	field_boost = "Field Boost",
	guiding = "Guiding Star",
	follow = "Follow Player",
	boosters = "Boosters",
	mondo = "Mondo Chick",
	windy = "Windy Bee",
	mob_loot = "Mob Loot",
	vicious = "Vicious Bee",
	rbc = "Robo Bear Challenge",
}
return function(s, state, actual, paused)
	local main = (state.Task1 and state.Task1.Name) or state.Context.FarmSource
	local sub = state.Task2 and state.Task2.Name
	local ctx = state.Context
	local activity = main and (names[main] or main:gsub("_", " ")) or "Checking tasks"
	local q = (main == "quests" or main == "quests_priority") and ctx.ActiveQuest
	local target = (main == "set_field" and s.field)
		or ((q or names[main] and main ~= "claim_quests" and main ~= "planters") and state.FieldName)
	if s.stop_everything or not s.autofarm or paused or not state.Humanoid or state.Humanoid.Health <= 0 then
		activity = if s.stop_everything
			then "Stopped"
			elseif not s.autofarm then "Autofarm off"
			elseif paused then "Manual pause"
			else "Respawning"
		q, target, sub = nil, nil, nil
	end
	return {
		"Activity: " .. activity,
		"Selected: " .. s.field,
		"Current: " .. (actual or "Outside fields"),
		"Target: " .. (target or "-"),
		"NPC: " .. (q and q.NPC or "-"),
		"Quest: " .. (q and q.Title or "-"),
		"Objective: " .. (q and ctx.QuestGoal or "-"),
		"Action: " .. (sub and sub:gsub("_", " ") or "-"),
	}
end
