local Manager = require("@s/core/manager")
local Config = require("@s/core/config")
local S = Config.State
local State = require("@s/state")
local Services = require("@s/services")
local Remotes = require("@s/remotes")
local Policy = require("@s/features/stickers")
local Movement = require("@s/movement")
local paused = require("@s/features/manual_pause")

local nextCheck = 0
local pending
local api
local machineReady = false

local function loadApi()
	if not api then
		local storage = Services.ReplicatedStorage
		local file = require(storage.Stickers.StickerFile)
		local stack = require(storage.StickerStack)
		local machine = require(storage.StickerStack.StickerStackMachine)
		assert(
			type(file.FromData) == "function"
				and type(stack.IsOffCooldown) == "function"
				and type(stack.GetDonatableStickerFiles) == "function"
				and type(machine.IsAnimating) == "function"
				and type(machine.InitListeners) == "function",
			"Sticker API unavailable"
		)
		api = { file = file, stack = stack, machine = machine, definitions = Remotes.StickerTypes }
	end
	return api
end

local function tell(message)
	if State.Notify then
		State.Notify("Stickers", message)
	end
end

local function stop(kind, reason)
	Config.Set(kind, false)
	tell(reason)
end

local function active(context, kind)
	return S[kind] and S.autofarm and State.Active and not context.Cancelled and not paused()
end

local function refresh()
	nextCheck = 0
	Manager.Cancel("stacker", S.stacker or S.stacker_discard, State.Task1, "Cancelled", true)
end

local function run(context)
	local now = os.clock()
	if now < nextCheck then
		return true
	end
	nextCheck = now + 2
	local data = Remotes.Cache()
	if pending then
		if Policy.Confirmed(pending, data) then
			pending = nil
		elseif now >= pending.expires then
			local kind = pending.kind
			pending = nil
			stop(kind, "Action not confirmed. Re-enable manually to retry.")
			return false
		else
			return true
		end
	end
	if not data then
		return true
	end
	local challenge = data.RoboChallenges and data.RoboChallenges.ActiveChallenge
	if challenge and challenge.RoundState and challenge.RoundState ~= "Complete" and challenge.RoundState ~= "Lost" then
		return true
	end

	local ok, adapter = pcall(loadApi)
	if not ok then
		Config.Set("stacker", false)
		Config.Set("stacker_discard", false)
		tell("Sticker API unavailable. No action was sent.")
		return false
	end

	if active(context, "stacker") then
		local choice, name = Policy.StackChoice(data, S, adapter)
		if choice then
			local toys = workspace:FindFirstChild("Toys")
			local toy = toys and toys:FindFirstChild("Sticker Stack")
			local platform = toy and toy:FindFirstChild("Platform")
			if not platform or not platform:IsA("BasePart") then
				stop("stacker", "Sticker Stack platform unavailable.")
				return false
			end
			if not Movement.Move(platform.Position, "Sticker Stack") or not active(context, "stacker") then
				nextCheck = os.clock() + 15
				return false
			end
			if not State.Root or (State.Root.Position - platform.Position).Magnitude > 12 then
				nextCheck = os.clock() + 15
				return false
			end
			-- A walk may take time. Revalidate the exact current book and cooldown.
			data = Remotes.Cache()
			choice, name = Policy.StackChoice(data, S, adapter)
			if not choice or not active(context, "stacker") then
				return true
			end
			if not machineReady then
				adapter.machine.InitListeners()
				machineReady = true
			end
			pending = { kind = "stacker", before = Policy.StackTimestamp(data), expires = os.clock() + 15 }
			State.Console.Status(nil, "Sticker Stack:", name)
			Remotes.Event.StickerStackActivate(choice)
			return false
		end
	end

	if active(context, "stacker_discard") then
		-- Never consume a sticker reserved in the stacking list, or one placed on a hive.
		data = Remotes.Cache()
		local choice, name, key = Policy.DiscardChoice(data, S, adapter)
		if choice then
			local n = Policy.Count(data, key)
			if not n or n < 1 or not active(context, "stacker_discard") then
				return true
			end
			pending = { kind = "stacker_discard", key = key, before = n, expires = os.clock() + 15 }
			State.Console.Status(nil, "Discarding sticker:", name)
			Remotes.Event.StickerDiscard(choice, false)
			return false
		end
	end
	return true
end

Manager.Add("stacker", function(context)
	local ok, result = pcall(run, context)
	if ok then
		return result
	end
	-- An exception must never lead to recurring irreversible requests.
	Config.Set("stacker", false)
	Config.Set("stacker_discard", false)
	tell("Sticker action stopped after an error. Check inventory before retrying.")
	return false
end, { "Passive" })

Config.OnChange("stacker", refresh)
Config.OnChange("stacker_tickets", refresh)
Config.OnChange("stacker_stickers", refresh)
Config.OnChange("stacker_discard", function(value, _, loaded)
	if loaded and value then
		Config.Set("stacker_discard", false, true)
	end
	refresh()
end)
Config.OnChange("discard_stickers", function()
	-- Changing the destructive allowlist requires a fresh confirmation.
	if S.stacker_discard then
		Config.Set("stacker_discard", false)
		tell("Discard list changed. Re-enable Auto Discard to confirm.")
	end
	refresh()
end)
if S.stacker_discard then
	Config.Set("stacker_discard", false, true)
end
refresh()
return nil
