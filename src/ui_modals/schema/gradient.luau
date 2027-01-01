const UI = require("@s/ui_schema/builder")
return UI.Tab("Gradient", "", {
	UI.Folder("Gradient", {
		UI.ColorPicker("Secondary Color", "gradient_secondary", "#A855F7"),
		UI.Slider("Primary intensity (%)", "gradient_strength_a", 0, 100, 100),
		UI.Slider("Primary transition (ms)", "gradient_time_a", 0.5, 5000, 2000, { Step = 0.5 }),
		UI.Slider("Secondary intensity (%)", "gradient_strength_b", 0, 100, 100),
		UI.Slider("Secondary transition (ms)", "gradient_time_b", 0.5, 5000, 2000, { Step = 0.5 }),
	}),
})
