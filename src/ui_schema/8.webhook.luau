const UI = require("@s/ui_schema/builder")

return UI.Tab("Webhook", "rbxassetid://10723426722", {
	UI.Folder("Webhook", {
		UI.Switch("Enable Webhook", "webhook", false),
		UI.TextBox("Webhook URL", "webhook_url", ""), --todo add guide with images on how to get webhook url
		UI.Slider("Webhook Interval (minutes)", "webhook_interval", 1, 60, 3),
		UI.Button("Send Test", "webhook_test"),
	}, { Enabled = true }),

	UI.Folder("Webhook Settings", {
		UI.Switch("Send Honey Per Hour", "webhook_hour", false),
		UI.Switch("Send Session Honey", "webhook_session", false),
		UI.Switch("Send Uptime", "webhook_uptime", false),
		UI.Switch("Send Balloon Pollen", "webhook_balloon", true),
		UI.Switch("Send Nectars", "webhook_nectars", true),
		UI.Switch("Send Planters", "webhook_planters", true),
		UI.Switch("Send Items", "webhook_items", true),
		UI.Switch("Send Console", "webhook_console", false),
		UI.Switch("Send Quest Done", "webhook_quest_done", false),
		UI.Switch("Send Stickers", "webhook_stickers", false),
		UI.Switch("Send Beequips", "webhook_beequips", false),
		UI.Switch("Send Digital Bee Drives", "webhook_drives", true),
		UI.Switch("Send Dapper Bear Shop", "webhook_dappershop", true),
		UI.Switch("Send Disconnect", "webhook_disconnect", false),
		UI.TextBox("Disconnect Ping ID", "webhook_disconnect_id", ""),
	}, { Right = true, Enabled_D = true }),

	UI.Folder("Graph Settings", {
		UI.Switch("Enabled", "webhook_graph", false),
		UI.TextBox("Webhook URL", "webhook_graph_url", ""),
		UI.Slider("Graph Interval (minutes)", "webhook_chart_interval", 1, 120, 60),
		UI.Label("Requires Send Session Honey"),
		UI.Switch("Include Backpack", "webhook_chart_bag", false),
		UI.Switch("Include Buff Uptime", "webhook_chart_buffs", false),
		UI.Switch("Include Activity", "webhook_chart_activity", false),
		UI.Button("Send Test (Graph)", "webhook_graph_test"),
	}),

	UI.Folder("Lag Analytics", {
		UI.Switch("FPS Monitoring", "lag_enabled", false),
		UI.Slider("Sample Interval (minutes)", "lag_slice", 1, 30, 10),
		UI.Slider("Report Interval (minutes)", "lag_period", 30, 300, 60),
		UI.Slider("Stutter Threshold (ms)", "lag_stutter", 10, 200, 50),
		UI.Slider("Freeze Threshold (ms)", "lag_freeze", 201, 2000, 250),
		UI.Slider("Low FPS Alert (0 = off)", "lag_floor", 0, 240, 30),
		UI.TextBox("Webhook URL (optional)", "lag_url", ""),
		UI.Button("Send Report Now", "lag_send"),
		UI.Label("Monitoring disabled", "lag_info"),
	}, { Right = true }),
	UI.Folder("Dashboard", {
		UI.Switch("Enable Dashboard", "dashboard", false),
		UI.TextBox("API Key", "dashboard_key", ""),
		UI.Button("Copy Link", "dashboard_copy"),
	}),
})
