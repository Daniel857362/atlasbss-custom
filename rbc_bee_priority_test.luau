local fs = require("@lune/fs")
local luau = require("@lune/luau")
local function read(p)
	return fs.readFile(p)
end
local P = luau.load(read("src/features/rbc_bee_priorities.luau"))()
local n = 0
local function check(v, msg)
	assert(v, msg)
	n += 1
end
local score = luau.load("local require=...\n" .. read("src/features/rbc_score.luau"))(function()
	return P
end)
local names = {}
for name in string.gmatch(read("src/remotes/types_gen/egg_types.luau"), '"([%a]+)BeeJelly"') do
	names[name] = true
end
for _, name in P.Names do
	check(names[name], name)
	names[name] = nil
end
check(next(names) == nil, "all known bee types exposed exactly once")
local schema = read("src/ui_modals/schema/rbc_bee_priorities.luau")
local defs = {}
local builder = {
	Tab = function(_, _, x)
		return x
	end,
	Folder = function(_, x)
		return x
	end,
	Slider = function(_, id, min, max, default)
		check(not defs[id])
		check(min == 0 and max == 20)
		defs[id] = default
		return {}
	end,
}
luau.load("local require=...\n" .. schema)(function(k)
	return if k == "@s/ui_schema/builder" then builder else P
end)
local count = 0
for _ in defs do
	count += 1
end
check(count == #P.Names * 3)
check(P.default("Red", "Precise") == 14 and P.default("Blue", "Tadpole") == 14 and P.default("White", "Gummy") == 9)
local state = table.clone(defs)
state.rbc_preset = "Red"
local digital = P.key("Red", "Digital")
local basic = P.key("Red", "Basic")
state[digital] = 0
state[basic] = 20
check(score.bee({ Type = "Basic", Lvl = 1 }, "Red", state) > score.bee({ Type = "Digital", Lvl = 99 }, "Red", state))
check(score.bee({ Type = "Digital", Lvl = 1 }, "Blue", state) > score.bee({ Type = "Basic", Lvl = 25 }, "Blue", state))
check(score.bee({ Type = "Basic", Lvl = 5 }, "Red", state) > score.bee({ Type = "Basic", Lvl = 1 }, "Red", state))
check(score.bee({ Type = "Digital" }, "Red", state) ~= nil, "zero is not a forbidden pick")
check(score.bee({ Type = "FutureBee" }, "Red", state) == 1)
check(score.bee(nil, "Red", state) == nil and score.bee({}, "Red", state) == nil)
for _, v in { math.huge, -math.huge, 0 / 0, "bad" } do
	check(P.priority({ [basic] = v }, "Red", "Basic") == 1)
end
check(P.priority({ [basic] = 99 }, "Red", "Basic") == 20 and P.priority({ [basic] = -9 }, "Red", "Basic") == 0)
-- Real modal, with mocked Roblox UI elements only.
local function signal()
	local s = { f = {} }
	function s:Connect(fn)
		table.insert(self.f, fn)
	end
	function s:Once(fn)
		self:Connect(fn)
	end
	function s:fire(...)
		for _, fn in table.clone(self.f) do
			fn(...)
		end
	end
	return s
end
local listeners, updates, sliders = {}, {}, {}
local modal, heading, reset
local config = { State = state }
config.Subscribe = function(id, fn)
	listeners[id] = listeners[id] or {}
	table.insert(listeners[id], fn)
	return function()
		local i = table.find(listeners[id], fn)
		if i then
			table.remove(listeners[id], i)
		end
	end
end
config.GetUpdateEvent = function(id)
	return updates[id]
end
config.Set = function(id, value)
	state[id] = value
	for _, fn in listeners[id] or {} do
		fn(value)
	end
end
local function req(k)
	if k == "@s/core/config" then
		return config
	elseif k == "@s/features/rbc_bee_priorities" then
		return P
	elseif k == "@s/library/elements/modal" then
		return function()
			local d = signal()
			local search = signal()
			modal = {
				Instance = {
					Destroying = d,
					Destroy = function()
						d:fire()
						table.clear(updates)
					end,
				},
				Box = { TextBox = {
					Text = "",
					GetPropertyChangedSignal = function()
						return search
					end,
				} },
				search = search,
			}
			return modal
		end
	elseif k == "@s/library/elements/label" then
		return function(_, title)
			local t = { Text = title }
			if title == "" then
				heading = t
			end
			return t
		end
	elseif k == "@s/library/elements/button" then
		return function()
			reset = signal()
			return { Activated = reset }
		end
	elseif k == "@s/library/elements/slider" then
		return function(_, name, id, min, max, initial, onChange)
			local s = { value = initial, Visible = true }
			function s:change(v)
				onChange(id, v)
			end
			updates[id] = function(v)
				s.value = v
			end
			sliders[name] = s
			return s
		end
	elseif k == "@s/library/show_if" then
		return {
			SetVisible = function(row, b)
				row.Visible = b
			end,
		}
	end
	error(k)
end
local open = luau.load("local require,Vector2=...\n" .. read("src/ui_modals/rbc_bee_priorities.luau"))(req, {
	new = function(...)
		return { ... }
	end,
})
open({})
check(heading.Text == "Editing Red preset")
check(sliders["Basic Bee"].value == 20 and sliders["Digital Bee"].value == 0)
sliders["Digital Bee"]:change(19)
check(state[digital] == 19 and sliders["Digital Bee"].value == 19)
config.Set("rbc_preset", "Blue")
check(heading.Text == "Editing Blue preset" and sliders["Digital Bee"].value == 18)
sliders["Digital Bee"]:change(3)
check(state[P.key("Blue", "Digital")] == 3 and state[digital] == 19)
modal.Box.TextBox.Text = "digital"
modal.search:fire()
check(sliders["Digital Bee"].Visible and not sliders["Basic Bee"].Visible)
reset:fire()
check(state[P.key("Blue", "Digital")] == 18 and state[digital] == 19, "reset affects only selected preset")
config.Set("rbc_preset", "White")
check(sliders["Gummy Bee"].value == 9)
sliders["Gummy Bee"]:change(20)
check(state[P.key("White", "Gummy")] == 20)
open({})
for _, list in listeners do
	check(#list == 0, "modal subscriptions released")
end
open({})
check(sliders["Gummy Bee"].value == 20)
open({})
for _, list in listeners do
	check(#list == 0)
end
-- Actual config generation/export/import with mocked Roblox service.
local serde = require("@lune/serde")
local services = {
	HttpService = {
		JSONEncode = function(_, v)
			return serde.encode("json", v)
		end,
		JSONDecode = function(_, v)
			return serde.decode("json", v)
		end,
	},
}
local cstate = { ActiveConfig = "old" }
local ctask = {
	spawn = function(fn, ...)
		fn(...)
	end,
}
local real = luau.load("local require,task=...\n" .. read("src/core/config.luau"))(function(k)
	if k == "@s/types" then
		return {}
	elseif k == "@s/state" then
		return cstate
	elseif k == "@s/services" then
		return services
	end
	error(k)
end, ctask)
local b = luau.load("local require=...\n" .. read("src/ui_schema/builder.luau"))(function()
	return {}
end)
local actual = luau.load("local require=...\n" .. schema)(function(k)
	return if k == "@s/ui_schema/builder" then b else P
end)
real.GenerateDefaults({ actual })
check(real.Defaults[digital] == 18 and real.Defaults[basic] == 1)
local files = luau.load("local require,task=...\n" .. read("src/features/config/files.luau"))(function(k)
	if k == "@s/state" then
		return cstate
	elseif k == "@s/core/config" then
		return real
	elseif k == "@s/features/config/autoload" then
		return {}
	elseif k == "@s/movement/field" then
		return { FieldNames = {} }
	elseif k == "@s/services" then
		return services
	end
	error(k)
end, ctask)
check(files.ImportJSON("{}", "legacy"))
check(real.State[digital] == 18)
real.Set(digital, 0, true)
real.Set(P.key("Blue", "Digital"), 20, true)
local saved = real.Export(true)
check(files.ImportJSON("{}", "other"))
check(real.State[digital] == 18)
check(files.ImportJSON(saved, "restored"))
check(real.State[digital] == 0 and real.State[P.key("Blue", "Digital")] == 20)
check(files.ImportJSON('{"rbc_bee_red_digital":99,"rbc_bee_blue_digital":-7}', "invalid"))
check(real.State[digital] == 20 and real.State[P.key("Blue", "Digital")] == 0)
-- Existing RBC button was unbound; assert it is adjacent and wired.
local main = read("src/ui_schema/7.rbc.luau")
local ix = string.find(main, '"rbc_preset"', 1, true)
local btn = string.find(main, '"rbc_beepriority_open"', 1, true)
local drives = string.find(main, '"rbc_buy_drives"', 1, true)
check(ix < btn and btn < drives)
check(string.find(read("src/ui_config_actions/library.luau"), "Modals.RbcBeePriorities(library)", 1, true))
print("RBC bee priority UI/config checks:", n)
