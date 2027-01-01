local UI = require("@s/ui_schema/builder")
return UI.Tab("Anti Лаг", "rbxassetid://10723407389", {
	UI.Folder("Очистка Atlas", {
		UI.Switch("Автоочистка старых данных", "lag_auto", false),
		UI.Slider("Интервал очистки (мин)", "lag_clean_min", 1, 180, 30),
		UI.Switch("Старые логи и история", "lag_logs", true),
		UI.Switch("Просроченные кэши", "lag_caches", true),
		UI.Switch("Неактивные соединения", "lag_connections", true),
		UI.Switch("Старые метки маршрута Atlas", "lag_visuals", false),
		UI.Button("Очистить сейчас", "lag_clean"),
	}, { Enabled = true }),
	UI.Folder("Последняя очистка", {
		UI.Label("Время: —", "lag_when"),
		UI.Label("Удалено: —", "lag_removed"),
		UI.Label("Lua MB: —", "lag_heap"),
		UI.Label("Всего MB: —", "lag_total"),
		UI.Label("Статус: ожидание", "lag_status"),
	}, { Enabled = true, Right = true }),
})
