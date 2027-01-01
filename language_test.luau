local luau = require("@lune/luau")
local fs = require("@lune/fs")
local dict = require("./src/library/ru")
local L = luau.load("local require=...\n" .. fs.readFile("src/library/language.luau"))(function()
	return dict
end)
assert(L.lower("ЁЖИК ВаСя") == "ёжик вася")
local function event()
	local t = {}
	function t:Connect(fn)
		self.fn = fn
		return {
			Disconnect = function()
				self.fn = nil
			end,
		}
	end
	t.Once = t.Connect
	return t
end
local function obj(text, literal)
	local signal = event()
	return {
		Text = text,
		signal = signal,
		GetAttribute = function()
			return literal
		end,
		IsA = function(_, kind)
			return kind == "TextLabel"
		end,
		GetPropertyChangedSignal = function()
			return signal
		end,
	}
end
local field, tab, boss = obj("   Field: Pine Tree Forest"), obj("Anti Lag", true), obj("Tunnel Bear: 1:05:48:47")
local screen = {
	DescendantAdded = event(),
	DescendantRemoving = event(),
	Destroying = event(),
	GetDescendants = function()
		return { field, tab, boss }
	end,
}
local switch
local cfg = {
	State = { ui_language = "English" },
	Subscribe = function(_, f)
		switch = f
		return function()
			switch = nil
		end
	end,
}
L.bind(screen, cfg)
assert(field.Text == "   Field: Pine Tree Forest" and not field.signal.fn)
cfg.State.ui_language = "Русский"
switch()
assert(field.Text == "   Поле: Сосновый лес", field.Text)
assert(tab.Text == "Anti Lag" and boss.Text == "Туннельный медведь: 1:05:48:47", boss.Text)
boss.Text = "Tunnel Bear: Ready ✅"
boss.signal.fn()
assert(boss.Text == "Туннельный медведь: Готово ✅", boss.Text)
local added = obj("Auto Cleanup")
screen.DescendantAdded.fn(added)
assert(added.Text == "Автоочистка")
screen.DescendantRemoving.fn(added)
assert(not added.signal.fn and added.Text == "Auto Cleanup")
cfg.State.ui_language = "English"
switch()
assert(field.Text == "   Field: Pine Tree Forest" and boss.Text == "Tunnel Bear: Ready ✅" and not boss.signal.fn)
cfg.State.ui_language = "Русский"
switch()
screen.Destroying.fn()
assert(not switch and not field.signal.fn)
local n = 0
for _, file in fs.readDir("src/ui_schema") do
	if file:match("^%d") then
		for kind, key in fs.readFile("src/ui_schema/" .. file):gmatch('UI%.(%w+)%(%s*"([^"]+)"') do
			if kind ~= "Tab" and kind ~= "NavBar" then
				assert(dict[key], key)
				n += 1
			end
		end
	end
end
print("PASS English/Russian runtime toggle, timers, cleanup, tab preservation, labels", n)
local translate = luau.load("local require=...\n" .. fs.readFile("src/integrations/discord_ru.luau"))(function(k)
	return if k == "@s/library/ru" then dict else L
end)
local embed = {
	author = { name = "Honey Update - Velocity" },
	fields = {
		{ name = "Nectars:", value = "Comforting 10:00:00" },
		{ name = "Items:", value = "Ticket: 30" },
		{ name = "Session Honey:", value = "16.5B" },
		{ name = "Samples • 12:00", value = "Stutters 1" },
	},
}
translate({ embeds = { embed } })
assert(embed.fields[1].name == "Нектары:" and embed.fields[1].value == "Успокаивающий 10:00:00")
assert(
	embed.fields[2].value == "Билет: 30"
		and embed.fields[3].name == "Мёд за сессию:"
		and embed.fields[4].value == "Статтеры 1"
)
print("PASS Discord labels and values")
local read = fs.readFile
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
local configReal = luau.load("local require,task=...\n" .. read("src/core/config.luau"))(function(k)
	if k == "@s/types" then
		return {}
	elseif k == "@s/state" then
		return cstate
	elseif k == "@s/services" then
		return services
	end
	error(k)
end, ctask)
local builderReal = luau.load("local require=...\n" .. read("src/ui_schema/builder.luau"))(function()
	return {}
end)
local home = luau.load("local require=...\n" .. read("src/ui_schema/1.home.luau"))(function()
	return builderReal
end)
configReal.GenerateDefaults({ home })
assert(configReal.State.ui_language == "English")
local fakeFiles = {}
local files = luau.load("local require,task,isfile,readfile=...\n" .. read("src/features/config/files.luau"))(
	function(k)
		if k == "@s/state" then
			return cstate
		elseif k == "@s/core/config" then
			return configReal
		elseif k == "@s/features/config/autoload" then
			return {}
		elseif k == "@s/movement/field" then
			return { FieldNames = {} }
		elseif k == "@s/services" then
			return services
		end
		error(k)
	end,
	ctask,
	function(path)
		return fakeFiles[path] ~= nil
	end,
	function(path)
		return assert(fakeFiles[path])
	end
)
configReal.Set("ui_language", "Русский", true)
local saved = configReal.Export(true)
assert(files.ImportJSON("{}", "old") and configReal.State.ui_language == "English")
assert(files.ImportJSON(saved, "restored") and configReal.State.ui_language == "Русский")
print("PASS English default, Russian profile roundtrip")
