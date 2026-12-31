local fs = require("@lune/fs")
local luau = require("@lune/luau")

-- Execute the actual source task entry points with local mocks. No Roblox game,
-- executor, network call, or minified-variable-name dependency.
local now = 0
local checks = 0
local locked
local S = { quest_enabled = true, quest_petals = true, quest_petal_priority = true, field = "Home" }
local Items = { Bloom = {}, Field = { A = { Petal = {} }, B = { Petal = {} }, Home = { Petal = {} } } }
local FieldNames = { A = true, B = true, Home = true }
local State = { FieldName = "Home", Console = { Status = function() end }, Root = { Position = { X=0, Y=0, Z=0 } } }
local Q = { List = {}, Tasks = {} }
local actions, subscribers, tasks, enabledTasks = {}, {}, {}, {}
local function available(name)
	return FieldNames[name] and locked ~= name
end
local function resetQuest()
	Q.Current = nil
	table.clear(Q.Tasks)
end
local manager = {
	Add = function(name, callback) tasks[name] = callback end,
	Cancel = function() end,
	EnabledTasks = enabledTasks,
}
local Config = {
	State = S,
	Values = S,
	OnChange = function(name, callback) actions[name] = callback end,
	Subscribe = function(name, callback) subscribers[name] = callback end,
}
local field = {
	FieldNames = FieldNames, Find = function(pos) return pos end,
	Set = function(name) State.FieldName = name end,
	ListBlue = function() return {} end,
	ListRed = function() return {} end,
	ListWhite = function() return {} end,
}
local function noop() end
local farmed
local deps = {
	["@s/core/action_pace"] = { ordinary = function() return false end },
	["@s/types"] = {}, ["@s/core/manager"] = manager, ["@s/state"] = State,
	["@s/core/config"] = Config,
	["@s/features/quests"] = { State = Q, Refresh = noop, Reset = resetQuest },
	["@s/movement/field"] = field,
	["@s/features/field_available"] = available,
	["@s/utils/constants/petal_fields"] = { Red = {"A"}, Blue = {"B"} },
	["@s/listeners/state"] = { Items = Items },
	["@s/listeners/events/flowers"] = noop,
	["@s/listeners/hooks/blooms"] = noop,
	["@s/listeners/events/puffshrooms"] = noop,
	["@s/listeners/get_item_field"] = function(_, data) return data.Field end,
	["@s/tasks/farm/utils/hit"] = function() return false end,
	["@s/tasks/farm/utils/check_range"] = function() return true end,
	["@s/movement"] = { FarmParticle = function(pos) farmed=pos; return false end },
}
local function loadTask(path)
	luau.load("local require, os = ...\n" .. fs.readFile(path))(
		function(key) return assert(deps[key], "Unexpected dependency: " .. key) end,
		{ clock = function() return now end }
	)
end
loadTask("src/tasks/main/quests.luau")
loadTask("src/tasks/farm/particles/blooms.luau")
loadTask("src/tasks/farm/particles/petals.luau")

local q = {Type="Petals",Color="Red",Title="Q",NPC="NPC",Description="Red petals"}
local regular = {Type="Farm",Title="Regular",Field="Home"}
Q.List = {regular,q}
local function check(time, selected, priority)
	now = time
	local context = {}
	local result = tasks.quests(context)
	assert(context.ActiveQuest == selected, tostring(time).." selected "..tostring(context.ActiveQuest and context.ActiveQuest.Title))
	assert((Q.Tasks.MatchBloom ~= nil) == priority, "Priority flag")
	assert(result == (if selected then "farm" else true), "Scheduler result")
	if selected then assert(Q.Current == selected, "Current quest") end
	checks += 1
	return context
end
local function expectField(name)
	assert(State.FieldName==name, "Expected "..name.."; found "..State.FieldName)
	checks += 1
end

check(0,regular,false)
expectField("Home")
Items.Bloom[1]={Position="A",Petals={"Blue","RED"}}
check(9.99,regular,false)
check(10,q,true)
expectField("A")
Items.Field.B.Petal[1]={Color="red",End=30}
check(19,q,true)
expectField("A")
check(20,q,true)
expectField("B")
S.field="B"
subscribers.field()
check(20.1,q,true)
expectField("B")
check(30,q,true) -- cache remains valid until next scan
check(30.2,q,true)
expectField("A") -- expired petal no longer outranks bloom
locked="A"
check(31,regular,false)
expectField("Home")
locked=nil
Items.Bloom[1].Position=nil
check(41,regular,false)
Items.Bloom[1].Position="B"
q.Field="A"
check(51,regular,false)
q.Field=nil
check(61,q,true)
expectField("B")
q.Field="A" -- mutate the same fixture table; cached identity must not follow it
check(62,regular,false)
q.Field=nil
Items.Bloom[1]=nil
S.field="Home"
check(72,regular,false)
assert(S.field=="Home")
Items.Bloom[2]={Position="A",Petals={"Blue"}}
check(82,regular,false)
q.Color="Any"
check(92,q,true)
expectField("A")
Q.List={regular}
check(93,regular,false)
Q.List={regular,q}
for _=1,100 do
	S.quest_petal_priority=false
	actions.quest_petal_priority()
	check(94,regular,false)
	S.quest_petal_priority=true
	actions.quest_petal_priority()
	check(94,q,true)
end
S.quest_enabled=false
check(95,regular,false)
S.quest_enabled=true
S.quest_petals=false
check(96,regular,false)
S.quest_petals=true
actions.quest_petals()
check(97,q,true)
expectField("A")

-- Explicit priority-mode filters during actual bloom/petal task execution.
q.Color="Red"
Items.Bloom[2]={Position={X=1,Y=0,Z=1},Field="A",Petals={"Blue"}}
Items.Bloom[3]={Position={X=4,Y=0,Z=4},Field="A",Petals={"Red"}}
actions.quest_petal_priority()
check(100,q,true)
expectField("A")
assert(not S.blooms and not S.blooms_red)
local ctx = {}
assert(tasks.blooms(ctx)==true and ctx.Origin==Items.Bloom[3].Position and ctx.Range==25)
checks += 1
local unknown={X=1,Y=0,Z=1}
local expired={X=2,Y=0,Z=2}
local blue={X=3,Y=0,Z=3}
local red={X=4,Y=0,Z=4}
Items.Field.A.Petal[unknown]={End=200}
Items.Field.A.Petal[expired]={Color="Red",End=99}
Items.Field.A.Petal[blue]={Color="Blue",End=200}
Items.Field.A.Petal[red]={Color="red",End=200}
farmed=nil
assert(tasks.petals({})==false and farmed==red, "Only live matching-color petal may be selected")
checks += 1
Items.Field.A.Petal[red]=nil
farmed=nil
assert(tasks.petals({})==true and not farmed)
checks += 1

S.quest_petal_priority=false
actions.quest_petal_priority()
Q.List={q,regular}
check(101,q,false) -- legacy field selection unchanged
expectField("A")
ctx={}
assert(tasks.blooms(ctx)==true and not ctx.Origin)
checks += 1
farmed=nil
assert(tasks.petals({})==false and farmed==unknown, "Legacy color behavior retained")
checks += 1
print("PASS", checks, "petal/bloom scheduler and farming checks using actual source task entry points")
