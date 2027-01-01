const Types = require("@s/types")
const StateConfig = require("@s/core/config").State

const StateHooks = require("@s/listeners/state")
const Hooks = StateHooks.List
const KillTimes = StateHooks.Items.KillTime
const ValidKill = require("@s/features/mob_timer_core").ValidKill
const MobLoot = require("@s/features/mob_loot")
const State = require("@s/state")
const Field = require("@s/movement/field")
const Manager = require("@s/core/manager")

const Events = require("@s/remotes").Events
const connection = getconnections(Events.ServerMonsterEvent.OnClientEvent)[1]
const func = connection and connection.Function
local original: (Types.MonsterEventData, ...unknown) -> ...unknown

local function observeKill(data)
	if
		type(data) ~= "table"
		or data.Action ~= "Kill"
		or not StateConfig.autofarm
		or not State.Active
		or StateConfig.stop_everything
	then
		return
	end
	local observed, opened = pcall(
		MobLoot.Observe,
		data,
		State,
		StateHooks.Items,
		StateConfig,
		Field.Find,
		os.clock(),
		workspace:GetServerTimeNow()
	)
	if observed and opened then
		Manager.CancelTask1("mob_loot")
	end
end
-- Observe the event directly, even if the game's first handler isn't available.
local signal = Events.ServerMonsterEvent.OnClientEvent
local direct = signal.Connect
if direct then
	require("@s/core/listeners").Add("atlasMobDrops", signal:Connect(observeKill))
end
const function on_event(data: Types.MonsterEventData, ...: unknown): ...unknown
	const action = data.Action

	if action == "Kill" then
		--[[ if webhook then
			const mob_type = data.MonsterType
			const amount = data.Amount or 1

			if whilelist[mobtype] then
				webhook.stats["Total Bug Kills"] += amount
			elseif bosswhitelist[mobtype] then
				webhook.stats["Total Boss Kills"] += amount
			elseif mobtype == "Windy Bee" then
				webhook.stats["Total Windy Kills"] += amount
			elseif string.find(mobtype, "Vicious Bee", 1, true) then
				webhook.stats["Total Vicious Kills"] += amount
			end
		end ]]

		const spawner = data.Spawner
		const kill_time = data.KillTime

		-- Existing hook only: don't let duplicate/out-of-order or invalid
		-- events overwrite newer server-confirmed per-spawner timestamps.
		const ok, now = pcall(workspace.GetServerTimeNow, workspace)
		if
			ok
			and type(spawner) == "string"
			and spawner ~= ""
			and type(kill_time) == "number"
			and ValidKill(kill_time, now)
			and kill_time > (KillTimes[spawner] or 0)
		then
			KillTimes[spawner] = kill_time
		end
		if ok and not direct then
			observeKill(data)
		end
	elseif action == "Damage" and StateConfig.hide_main then
		return
	end

	return original(data, ...)
end

if func then
	original = hookfunction(func, newcclosure(on_event))
	Hooks[func] = true
end
return nil
