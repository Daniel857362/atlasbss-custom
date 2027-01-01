const CreateSettings = require("@s/ui_modals/settings")

return {
	--no ui schema
	Changelogs = require("@s/ui_modals/changelogs"),
	LockFieldFAQ = require("@s/ui_modals/lock_field_faq"),

	DupedTokens = require("@s/ui_modals/duped_tokens"),
	PriorityTokens = require("@s/ui_modals/priority_tokens"),
	RbcBeePriorities = require("@s/ui_modals/rbc_bee_priorities"),
	CombatAmulet = require("@s/ui_modals/combat_amulet"),
	FarmPriorities = require("@s/ui_modals/farm_priorities"),

	Materials = require("@s/ui_modals/materials"),
	MemoryMatch = require("@s/ui_modals/memory_match"),
	Stickers = require("@s/ui_modals/stickers"),

	Blooms = CreateSettings(require("@s/ui_modals/schema/blooms")),
	Lobs = CreateSettings(require("@s/ui_modals/schema/lobs")),
	Petals = CreateSettings(require("@s/ui_modals/schema/petals")),
	Smiley = CreateSettings(
		require("@s/ui_modals/schema/smiley"),
		"Will always collect if smiley expires in less than 6 seconds"
	),

	Schemas = {
		require("@s/ui_modals/schema/gradient"),
		require("@s/ui_modals/schema/blooms"),
		require("@s/ui_modals/schema/duped_tokens"),
		require("@s/ui_modals/schema/farm_priorities"),
		require("@s/ui_modals/schema/lobs"),
		require("@s/ui_modals/schema/materials"),
		require("@s/ui_modals/schema/memory_match"),
		require("@s/ui_modals/schema/petals"),
		require("@s/ui_modals/schema/priority_tokens"),
		require("@s/ui_modals/schema/rbc_bee_priorities"),
		require("@s/ui_modals/schema/smiley"),
		require("@s/ui_modals/schema/stickers"),
	},
}
