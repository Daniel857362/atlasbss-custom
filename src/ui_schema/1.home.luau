const UI = require("@s/ui_schema/builder")

return UI.Tab("Home", "rbxassetid://10723415903", {
	UI.Folder("Global Controls", {
		UI.Dropdown("Language", "ui_language", { "English", "Русский" }, "English"),
		UI.Switch("Stop Everything", "stop_everything", false),
		UI.Switch("Check Field", "field_check", false),
		UI.Slider(
			"Check Interval (seconds)",
			"field_check_seconds",
			2,
			30,
			10,
			{ Indent = true, ShowIf = { Id = "field_check" } }
		),
		UI.Label("Field Check: Off", "field_check_status"),
	}, { Enabled = true }),
	UI.Folder("Home", {
		UI.Label("Uptime: 00:00:00", "uptime"),
		UI.Label("Server Uptime: 00:00:00", "server_uptime"),
		UI.Label("Session Honey: 0?", "session_honey"),
		UI.Label("Honey Per Hour: 0?", "honey_per_hour"),
		UI.Label("Honey Last Hour: 0?", "honey_last_hour"),
		UI.Button("Reset stats", "reset_stats"),
	}, { Enabled = true }),

	UI.Folder("Current Activity", {
		UI.Label("Activity: -", "activity_1"),
		UI.Label("Selected: -", "activity_2"),
		UI.Label("Current: -", "activity_3"),
		UI.Label("Target: -", "activity_4"),
		UI.Label("NPC: -", "activity_5"),
		UI.Label("Quest: -", "activity_6"),
		UI.Label("Objective: -", "activity_7"),
		UI.Label("Action: -", "activity_8"),
	}, { Right = true, Enabled = true }),
	UI.Folder("Credits", {
		UI.Label("Script by chris12089"),
		UI.Label("Dashboard by rosegoldisntgay"),
		UI.Label("Thanks to everyone who donated!"),
		UI.Button("Copy Discord", "discord_copy"),
	}, { Right = true, Enabled = true }),
})
