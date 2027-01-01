local UI = require("@s/ui_schema/builder")
return UI.Tab("Anti Lag", "rbxassetid://10723407389", {
	UI.Folder("Atlas Cleanup", {
		UI.Switch("Auto Cleanup", "lag_auto", false),
		UI.Slider("Cleanup Interval (minutes)", "lag_clean_min", 1, 180, 30),
		UI.Switch("Old Logs and History", "lag_logs", true),
		UI.Switch("Expired Cache Entries", "lag_caches", true),
		UI.Switch("Inactive Connections", "lag_connections", true),
		UI.Switch("Old Atlas Route Markers", "lag_visuals", false),
		UI.Button("Clean Now", "lag_clean"),
	}, { Enabled = true }),
	UI.Folder("Last Cleanup", {
		UI.Label("Time: —", "lag_when"),
		UI.Label("Removed: —", "lag_removed"),
		UI.Label("Lua MB: —", "lag_heap"),
		UI.Label("Total MB: —", "lag_total"),
		UI.Label("Status: Idle", "lag_status"),
	}, { Enabled = true, Right = true }),
})
