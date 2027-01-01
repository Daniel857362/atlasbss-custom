const Types = require("@s/types")
const Config = require("@s/core/config")
const StateConfig = Config.State
const Levels = require("@s/utils/token_levels")
const State = require("@s/state")
const Manager = require("@s/core/manager")
const canInterrupt = require("@s/utils/token_priority_interrupt")
const paused = require("@s/features/manual_pause")

const FindField = require("@s/movement/field").Find
const BearMorphIcons = require("@s/utils/constants/bear_morph")

const AbilityTokens = require("@s/utils/constants/priority/duped")
const PriorityTokens = require("@s/utils/constants/priority/tokens")

const StateHooks = require("@s/listeners/state")
const Hooks = StateHooks.List
const Items = StateHooks.Items

const Fields = Items.Field
const TokensIdMap = Items.TokensIdMap
const TaskPrioTokens = Items.TaskPrioTokens

const token_names: { [string]: string? } = {}
for _, list in { AbilityTokens, PriorityTokens.Ability, PriorityTokens.Loot, PriorityTokens.Treats } do
	for _, token in list do
		token_names[`rbxassetid://{token.Icon}`] = token.Name

	end
end

for _, icon in BearMorphIcons do
	token_names[icon] = "Bear Morph"
end

const item_icons: { [string]: boolean? } = {}
for _, decal in require("@s/services").ReplicatedStorage.EggTypes:GetChildren() do
	if decal:IsA("Decal") then
		local asset = string.match(decal.Texture, "%d+")
		item_icons[asset or decal.Texture] = true
	end
end

const buff_tokens: { read [string]: string? } = {
	["rbxassetid://1629649299"] = "Focus",
	["rbxassetid://1472256444"] = "Baby Love",
	["rbxassetid://4097473201"] = "Dark Heat",
	["rbxassetid://253828517"] = "Melody",
	["rbxassetid://4528208186"] = "Flame Fuel",
	["rbxassetid://8173559749"] = "Precision",
	["rbxassetid://1442859163"] = "Red Boost",
	["rbxassetid://1442863423"] = "Blue Boost",
}

const HONEY = "rbxassetid://1472135114"
const TREAT = "rbxassetid://2028574353"
const TOKEN_LINK = "rbxassetid://1629547638"

const Events = require("@s/remotes").Events
const func = getconnections(Events.CollectibleEvent.OnClientEvent)[1].Function
local original: (...unknown) -> ...unknown

const function on_event(name: string, t: unknown): ...unknown
	if name == "Spawn" then
		const data = t :: Types.TokenSpawnData
		const dur, pos, id, icon = data.Dur, data.Pos, data.ID, data.Icon
		const rainbow = data.Rainbow

		if not dur or not pos or not id or not icon then
			return original(name, data)
		end

		const field = FindField(pos) or "None"
		const field_bucket = Fields[field]

		if field_bucket then
			local bucket1: { [number]: any } = field_bucket.Token
			local bucket2: { [number]: any }?
			local value: any = pos
			local token_name: string?
			local normal_bucket: Types.TokenBucket?
			local normal_value: any

			local asset = string.match(tostring(icon), "%d+")
			local canonical = if asset then "rbxassetid://" .. asset else icon
			if canonical == HONEY or canonical == TREAT then
				bucket1 = field_bucket.TreatToken
			elseif canonical == TOKEN_LINK then
				bucket1 = field_bucket.TokenLink
			elseif rainbow then
				bucket1 = field_bucket.PriorityToken
				bucket2 = field_bucket.Sticker
			else
				const buff_name = buff_tokens[canonical]
				token_name = token_names[canonical]
				if buff_name then
					bucket1 = field_bucket.BuffToken
					value = { Pos = pos, Name = buff_name }
				end
				if token_name then
					normal_bucket, normal_value = bucket1, value
					if Levels.enabled(StateConfig, token_name, TaskPrioTokens) then
						bucket1, value = field_bucket.PriorityToken, pos
					end
				end

				if item_icons[asset or icon] then
					bucket2 = field_bucket.ItemToken
				end
			end

			const new_token = TokensIdMap[id] == nil
			bucket1[id] = value
			if bucket2 then
				bucket2[id] = pos
			end

			TokensIdMap[id] = {
				Spawned = os.clock(),
				End = os.clock() + dur,
				Bucket1 = bucket1,
				Bucket2 = bucket2,
				Name = token_name,
				Pos = pos,
				PriorityBucket = if token_name then field_bucket.PriorityToken else nil,
				NormalBucket = normal_bucket,
				NormalValue = normal_value,
			}
			local waiting = Items.AwaitDrop
   if waiting and waiting.field == field and os.clock() <= waiting.admitUntil and new_token then
    Manager.CancelTask1("mob_loot")
   end
   -- A fresh valuable token may wake the existing routine farm scheduler.
			-- Do not interrupt conversion, trips, precise/quest work, buffs, or danger handling.
			local task_name = if bucket1 == field_bucket.TokenLink then "token_link"
				elseif bucket1 == field_bucket.PriorityToken then "prio_token" else nil
			if rainbow and Levels.score(StateConfig,"Sticker")==0 or task_name=="token_link" and Levels.score(StateConfig,"Token Link")==0 then task_name=nil end
 if new_token and task_name and State.Root and canInterrupt(
				State, StateConfig, Manager, field, pos, dur, task_name, FindField(State.Root.Position), paused()
			) then
				Manager.CancelTask2(task_name)
			end
		end

		if not StateConfig.hide_tokens or StateConfig.hide_honey_tokens and icon ~= HONEY then
			return original(name, data)
		end
	elseif name == "Collect" then
		const data = t :: Types.TokenCollectData
		const id = data.ID
		const token = TokensIdMap[id]

		if token then
			TokensIdMap[id] = nil
			token.Bucket1[id] = nil

			const bucket2 = token.Bucket2
			if bucket2 then
				bucket2[id] = nil
			end
		end
	end

	if name ~= "Spawn" then
		return original(name, t)
	end
end

Config.Subscribe("priority_tokens", function()
	Levels.refresh(Items, StateConfig, os.clock())
end)

if func then
	original = hookfunction(func, newcclosure(on_event))
	Hooks[func] = true
end
return nil
