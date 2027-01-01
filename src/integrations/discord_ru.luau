local dict = require("@s/library/ru")
local labels = {
	["Honey Update - Velocity"] = "Отчёт по мёду — Velocity",
	Balloon = "Шар",
	["Dapper Shop"] = "Магазин щеголеватого медведя",
	Items = "Предметы",
	["Quests completed"] = "Завершённые задания",
	Beequips = "Экипировка пчёл",
	["Digital Bee Drives"] = "Диски цифровой пчелы",
	["Atlas • Low FPS"] = "Atlas • Низкий FPS",
	["Atlas • Lag Analytics"] = "Atlas • Аналитика лагов",
	["Possible causes"] = "Возможные причины",
	["Frame time spikes"] = "Пики времени кадра",
	["Memory • MB (change since previous sample)"] = "Память • МБ (изменение за срез)",
	["Anti Lag"] = "Очистка Atlas",
	Eggs = "Яйца",
	Waxes = "Воск",
	Rares = "Редкие",
	Others = "Прочее",
	Total = "Всего",
	Blessing = "Благословение",
	["No changes"] = "Без изменений",
	Glitched = "Сбойный",
}
local phrases = {
	{ "Samples •", "Срезы •" },
	{ "Trend •", "Динамика •" },
	{ " samples • step ", " срезов • шаг " },
	{ " • latest ", " • последний " },
	{
		"Metric        Base     Prev      Now    Delta",
		"Метрика       База     Пред   Сейчас    Измен",
	},
	{ "Time     FPS  Low  p95  St Fr  Lua MB   diff", "Время    FPS  Low  p95  Ст Фр  Lua МБ   изм." },
	{ "Frame ms", "Кадр мс " },
	{ "Max ms", "Макс мс" },
	{ "Stutters", "Статтеры" },
	{ "Freezes", "Фризы  " },
	{ "Sample max", "Сбор макс " },
	{ "Sample ms", "Сбор мс  " },
	{ "Memory tags unavailable", "Теги недоступны" },
	{ "Lua heap grew for ", "Память Lua растёт " },
	{ " consecutive samples. Change from baseline: ", " срезов подряд. От базы: " },
	{ " grew by ", " вырос на " },
	{ " since the previous sample.", " за срез." },
	{ "Frame time spikes occurred roughly every ", "Пики примерно каждые " },
	{
		"Peak freezes across four samples occurred roughly every ",
		"Пики фризов за четыре среза примерно каждые ",
	},
	{ "FPS fell below baseline by ", "Падение FPS относительно базы на " },
	{ "Token records increased by ", "Рост числа токенов на " },
	{
		"No sustained growth detected in available metrics.",
		"По доступным данным устойчивого роста нет.",
	},
	{ "Cleanups: ", "Очисток: " },
	{ "Removed: ", "Удалено: " },
	{ "Last: ", "Последняя: " },
	{ "Resets ", "Обновление " },
	{ " potential", " потенциала" },
	{ "Pollen: ", "Пыльца: " },
	{ " ms ", " мс " },
	{ " s.", " с." },
}
local function translate(text)
	if labels[text] then
		return labels[text]
	end
	if dict[text] then
		return dict[text]
	end
	for _, p in phrases do
		text = text:gsub((p[1]:gsub("(%W)", "%%%1")), p[2])
	end
	return (text:gsub("([%a][%a %-]*):", function(key)
		return (labels[key] or dict[key] or key) .. ":"
	end))
end
return function(payload)
	local embed = payload.embeds[1]
	if embed.author then
		embed.author.name = translate(embed.author.name)
	end
	if embed.footer then
		embed.footer.text =
			"Изменение к прошлому срезу • * неполный срез • местное время • Сбор = замер статистики Atlas"
	end
	for _, field in embed.fields do
		local old = field.name
		field.name = translate(old)
		local value = translate(field.value)
		if old == "Console:" then
			value = require("@s/library/language").ru(field.value)
		end
		if old == "Nectars:" or old == "Planters:" then
			for key, v in dict do
				if
					key:match(" Planter$")
					or key:match(" Field$")
					or key:match(" Patch$")
					or key == "Pine Tree Forest"
					or key == "The Planter Of Plenty"
				then
					value = value:gsub((key:gsub("%-", "%%-")), v)
				end
			end
			for _, k in { "Comforting", "Invigorating", "Motivating", "Refreshing", "Satisfying" } do
				value = value:gsub(k, dict[k])
			end
		end
		if utf8.len(value) <= 1024 then
			field.value = value
		end
	end
end
