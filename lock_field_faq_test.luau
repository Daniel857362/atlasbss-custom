local fs = require("@lune/fs")
local luau = require("@lune/luau")
local checks, created, rows, last = 0, 0, {}, nil
local function check(ok, label)
	assert(ok, label)
	checks += 1
	print("PASS " .. label)
end
local function createModal(_, _, title)
	created += 1
	local frame = { Destroyed = false }
	frame.Destroying = {
		Once = function(_, fn)
			frame.callback = fn
		end,
	}
	function frame:Destroy()
		self.Destroyed = true
		self.callback()
	end
	local box = { TextBox = {
		Destroy = function()
			frame.searchRemoved = true
		end,
	} }
	last = frame
	check(title == "Lock Field FAQ", "FAQ title")
	return { Instance = frame, Box = box }
end
local instance = {
	new = function(kind)
		check(kind == "TextLabel", "FAQ uses text labels")
		local row = {}
		table.insert(rows, row)
		return row
	end,
}
local enum = {
	AutomaticSize = { Y = "Y" },
	Font = { GothamBold = "Bold", GothamMedium = "Medium" },
	TextXAlignment = { Left = "Left" },
	TextYAlignment = { Top = "Top" },
}
local color = {
	new = function(...)
		return { ... }
	end,
}
local dim = {
	new = function(...)
		return { ... }
	end,
}
local modal = luau.load(
	"local require,Instance,Enum,Color3,UDim2=...\n" .. fs.readFile("src/ui_modals/lock_field_faq.luau")
)(function(key)
	if key == "@s/types" then
		return {}
	end
	assert(key == "@s/library/elements/modal")
	return createModal
end, instance, enum, color, dim)
local actions = {}
local lib = { Screen = {}, Main = {}, SetTitle = function() end, SetMobileToggle = function() end }
local config = {
	State = {},
	OnChange = function(id, f)
		actions[id] = f
	end,
}
local modals = { LockFieldFAQ = modal }
luau.load("local require=...\n" .. fs.readFile("src/ui_config_actions/library.luau"))(function(key)
	if key == "@s/types" then
		return {}
	elseif key == "@s/ui_modals" then
		return modals
	elseif key == "@s/core/config" then
		return config
	end
	error(key)
end)(lib)
check(type(actions.lock_farm_field_faq) == "function", "FAQ button action registered")
actions.lock_farm_field_faq()
check(created == 1 and #rows == 10 and last.searchRemoved, "click creates readable FAQ")
local full = ""
for i, row in rows do
	check(row.LayoutOrder == i and row.TextWrapped and row.Parent ~= nil, "ordered wrapped row " .. i)
	full ..= row.Text .. "\n"
end
for _, term in
	{
		"Follow Player",
		"Field Boost",
		"Farm Winds",
		"Guiding Star",
		"Farm in Planter Field",
		"honey and balloon conversion",
		"Windy loot",
		"Planting and harvesting",
		"Booster/toy",
		"cancel the current routine",
		"next eligible farming pass",
	}
do
	check(full:find(term, 1, true) ~= nil, "documents " .. term)
end
actions.lock_farm_field_faq()
check(created == 1 and last.Destroyed, "second click closes popup")
actions.lock_farm_field_faq()
check(created == 2 and not last.Destroyed, "can reopen after toggle")
last:Destroy()
actions.lock_farm_field_faq()
check(created == 3 and not last.Destroyed, "can reopen after close button")
local schema = fs.readFile("src/ui_schema/2.farming.luau")
local button = schema:find('UI.Button("Lock Field FAQ", "lock_farm_field_faq")', 1, true)
local switch = schema:find('UI.Switch("Lock Farm Field", "lock_farm_field", false)', 1, true)
check(button and switch and button > switch and button - switch < 100, "FAQ adjacent to Lock Farm Field")
print("Lock Field FAQ checks:", checks)
