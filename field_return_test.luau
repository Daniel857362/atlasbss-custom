local fs = require("@lune/fs")
local luau = require("@lune/luau")
local s =
	{ follow = "Test", follow_fields_bl = {}, winds_farm = true, autofarm = true, field = "Pine Tree Forest", field_check = true }
local state =
	{ Root = { Position = { X = 1, Z = 1 } }, Humanoid = { Health = 100 }, Context = {}, Active = true, Console = {
		Status = function() end,
	} }
local jobs, flags = {}, {}
local target = {
	Character = {
		FindFirstChild = function()
			return {
				Position = "Stump Field",
				IsA = function()
					return true
				end,
			}
		end,
	},
	IsA = function()
		return true
	end,
}
local dep = {
	["@s/state"] = state,
	["@s/core/manager"] = {
		Add = function(k, fn)
			jobs[k] = fn
		end,
		Cancel = function(k, v)
			flags[k] = v
		end,
		EnabledTasks = flags,
	},
	["@s/movement/field"] = {
		Find = function(p)
			return p
		end,
		Set = function(f)
			state.FieldName = f
		end,
		FieldNames = { ["Pine Tree Forest"] = true, ["Stump Field"] = true },
	},
	["@s/core/config"] = { State = s, OnChange = function() end },
	["@s/services"] = { Players = {
		FindFirstChild = function()
			return target
		end,
	} },
	["@s/features/follow"] = {},
	["@s/integrations/websocket"] = {},
	["@s/features/field_available"] = function()
		return true
	end,
	["@s/remotes"] = { GetBuffTile = function() end },
}
local now = 100
s.snail = true
dep["@s/core/config"].Subscribe = function() end
dep["@s/listeners/state"] = { Items = {} }
dep["@s/remotes"].IsMobReady = function()
	return true
end
dep["@s/features/field_check"] = require("./src/features/field_check")
for _, k in { "follow", "stump_snail", "set_field" } do
	luau.load("local require,os=...\n" .. fs.readFile("src/tasks/main/" .. k .. ".luau"))(function(p)
		return assert(dep[p], p)
	end, {
		clock = function()
			return now
		end,
	})
end
assert(jobs.follow({}) == "farm" and state.FieldName == "Stump Field")
target = nil
assert(jobs.follow({}) == true)
state.Root.Position = "Stump Field"
assert(jobs.stump_snail({}) == "farm")
now += 11
assert(jobs.stump_snail({}) == true)
assert(jobs.set_field({}) == "farm" and state.FieldName == "Pine Tree Forest")
dep["@s/listeners/state"].Items.StumpSnail = {
	Parent = true,
	FindFirstChildOfClass = function()
		return { Health = 10 }
	end,
}
assert(jobs.stump_snail({}) == "farm")
print("PASS stale follow, absent snail, Pine Tree Forest fallback and live snail")
