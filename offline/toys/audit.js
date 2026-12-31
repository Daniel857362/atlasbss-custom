/* Offline source-audit inventory and manually entered observations. */
(function(root,factory){
  "use strict";
  if(typeof module==="object"&&module.exports) module.exports=factory();
  else root.ToysAudit=factory();
})(typeof globalThis!=="undefined"?globalThis:this,function(){
  "use strict";
  const revision = "129a57c73c91c0f853d7e4d5a0655e54ad6b3bf4";
  const controls = [
  {
    "nav": "Toys",
    "group": "Toys",
    "id": "toys_enabled",
    "label": "Auto Toys",
    "status": "wired",
    "source": "src/tasks/main/toys.luau:226–245",
    "detail": "Master switch and setting refresh are connected.",
    "risk": "none"
  },
  {
    "nav": "Toys",
    "group": "Toys",
    "id": "honeystorm",
    "label": "Auto Honeystorm",
    "status": "partial",
    "source": "src/tasks/main/toys.luau:35; src/features/toys.luau:180–252,329–350",
    "detail": "Activation and bounded reward handling exist; confirmation and exact reward provenance are not guaranteed.",
    "risk": "none"
  },
  {
    "nav": "Toys",
    "group": "Toys",
    "id": "wealth_clock",
    "label": "Auto Wealth Clock",
    "status": "partial",
    "source": "src/tasks/main/toys.luau:34,71–83,175–224; src/features/toys.luau:329–344",
    "detail": "Normal and limited RBC routes exist; common activation timeout can be reported as success.",
    "risk": "none"
  },
  {
    "nav": "Toys",
    "group": "Toys",
    "id": "sprout_summoner",
    "label": "Auto Sprout Summoner",
    "status": "partial",
    "source": "src/tasks/main/toys.luau:36; src/features/toys.luau:317–374",
    "detail": "Handler exists; subsequent sprout observation depends on separately enabled Sprouts. Common activation confirmation gap.",
    "risk": "none"
  },
  {
    "nav": "Toys",
    "group": "Toys",
    "id": "meteor",
    "label": "Auto Meteor Shower",
    "status": "partial",
    "source": "src/tasks/main/toys.luau:37; src/features/toys.luau:69–97,329–344",
    "detail": "Mapped toy, with access requirements. Common activation confirmation gap; complete shower outcome unverified.",
    "risk": "none"
  },
  {
    "nav": "Toys",
    "group": "Dispensers",
    "id": "dispenser_blueberry",
    "label": "Auto Blueberry Dispenser",
    "status": "partial",
    "source": "src/tasks/main/toys.luau:47; src/features/toys.luau:69–97,112–178,329–344",
    "detail": "Connected to the shared handler; access, location and cooldown matter. Common activation confirmation gap; actual inventory change unverified.",
    "risk": "none"
  },
  {
    "nav": "Toys",
    "group": "Dispensers",
    "id": "dispenser_honey",
    "label": "Auto Honey Dispenser",
    "status": "partial",
    "source": "src/tasks/main/toys.luau:48; src/features/toys.luau:69–97,112–178,329–344",
    "detail": "Connected to the shared handler; access, location and cooldown matter. Common activation confirmation gap; actual inventory change unverified.",
    "risk": "none"
  },
  {
    "nav": "Toys",
    "group": "Dispensers",
    "id": "dispenser_strawberry",
    "label": "Auto Strawberry Dispenser",
    "status": "partial",
    "source": "src/tasks/main/toys.luau:49; src/features/toys.luau:69–97,112–178,329–344",
    "detail": "Connected to the shared handler; access, location and cooldown matter. Common activation confirmation gap; actual inventory change unverified.",
    "risk": "none"
  },
  {
    "nav": "Toys",
    "group": "Dispensers",
    "id": "dispenser_treat",
    "label": "Auto Treat Dispenser",
    "status": "partial",
    "source": "src/tasks/main/toys.luau:50; src/features/toys.luau:69–97,112–178,329–344",
    "detail": "Connected to the shared handler; access, location and cooldown matter. Common activation confirmation gap; actual inventory change unverified.",
    "risk": "none"
  },
  {
    "nav": "Toys",
    "group": "Dispensers",
    "id": "dispenser_coconut",
    "label": "Auto Coconut Dispenser",
    "status": "partial",
    "source": "src/tasks/main/toys.luau:51; src/features/toys.luau:69–97,112–178,329–344",
    "detail": "Connected to the shared handler; access, location and cooldown matter. Common activation confirmation gap; actual inventory change unverified. Includes a crab-availability condition.",
    "risk": "none"
  },
  {
    "nav": "Toys",
    "group": "Dispensers",
    "id": "dispenser_antpass",
    "label": "Auto Ant Pass Dispenser",
    "status": "partial",
    "source": "src/tasks/main/toys.luau:52; src/features/toys.luau:69–97,112–178,329–344",
    "detail": "Connected to the shared handler; access, location and cooldown matter. Common activation confirmation gap; actual inventory change unverified. Pass pickup is separate from starting the challenge.",
    "risk": "none"
  },
  {
    "nav": "Toys",
    "group": "Dispensers",
    "id": "dispenser_robopass",
    "label": "Auto Robo Pass Dispenser",
    "status": "partial",
    "source": "src/tasks/main/toys.luau:53; src/features/toys.luau:69–97,112–178,329–344",
    "detail": "Connected to the shared handler; access, location and cooldown matter. Common activation confirmation gap; actual inventory change unverified. Pass pickup is separate from starting the challenge.",
    "risk": "none"
  },
  {
    "nav": "Toys",
    "group": "Dispensers",
    "id": "dispenser_royaljelly",
    "label": "Auto Royal Jelly Dispenser",
    "status": "partial",
    "source": "src/tasks/main/toys.luau:54; src/features/toys.luau:69–97,112–178,329–344",
    "detail": "Connected to the shared handler; access, location and cooldown matter. Common activation confirmation gap; actual inventory change unverified.",
    "risk": "none"
  },
  {
    "nav": "Toys",
    "group": "Dispensers",
    "id": "dispenser_glue",
    "label": "Auto Glue Dispenser",
    "status": "partial",
    "source": "src/tasks/main/toys.luau:55; src/features/toys.luau:69–97,112–178,329–344",
    "detail": "Connected to the shared handler; access, location and cooldown matter. Common activation confirmation gap; actual inventory change unverified. Requires Gumdrops and has a special travel route.",
    "risk": "resource"
  },
  {
    "nav": "Toys",
    "group": "Beesmas",
    "id": "beesmas_feast",
    "label": "Auto Beesmas Feast",
    "status": "partial",
    "source": "src/tasks/main/toys.luau:39; src/features/toys.luau:180–282,329–350",
    "detail": "Connected seasonal toy. Requires the actual event object and availability; common confirmation gap. Reward collection not verified. The schema conditionally displays this control.",
    "risk": "none"
  },
  {
    "nav": "Toys",
    "group": "Beesmas",
    "id": "candles",
    "label": "Auto Candles",
    "status": "partial",
    "source": "src/tasks/main/toys.luau:40; src/features/toys.luau:180–282,329–350",
    "detail": "Connected seasonal toy. Requires the actual event object and availability; common confirmation gap. Reward collection not verified.",
    "risk": "none"
  },
  {
    "nav": "Toys",
    "group": "Beesmas",
    "id": "gingerbread_house",
    "label": "Auto Gingerbread House",
    "status": "partial",
    "source": "src/tasks/main/toys.luau:41; src/features/toys.luau:180–282,329–350",
    "detail": "Connected seasonal toy. Requires the actual event object and availability; common confirmation gap. Reward collection not verified.",
    "risk": "none"
  },
  {
    "nav": "Toys",
    "group": "Beesmas",
    "id": "onett_lid_art",
    "label": "Auto Onett's Lid Art",
    "status": "partial",
    "source": "src/tasks/main/toys.luau:42; src/features/toys.luau:180–282,329–350",
    "detail": "Connected seasonal toy. Requires the actual event object and availability; common confirmation gap. Reward collection not verified.",
    "risk": "none"
  },
  {
    "nav": "Toys",
    "group": "Beesmas",
    "id": "samovar",
    "label": "Auto Samovar",
    "status": "partial",
    "source": "src/tasks/main/toys.luau:43; src/features/toys.luau:180–282,329–350",
    "detail": "Connected seasonal toy. Requires the actual event object and availability; common confirmation gap. Reward collection not verified.",
    "risk": "none"
  },
  {
    "nav": "Toys",
    "group": "Beesmas",
    "id": "stockings",
    "label": "Auto Stockings",
    "status": "partial",
    "source": "src/tasks/main/toys.luau:44; src/features/toys.luau:180–282,329–350",
    "detail": "Connected seasonal toy. Requires the actual event object and availability; common confirmation gap. Reward collection not verified.",
    "risk": "none"
  },
  {
    "nav": "Toys",
    "group": "Beesmas",
    "id": "snow_machine",
    "label": "Auto Snow Machine",
    "status": "partial",
    "source": "src/tasks/main/toys.luau:45; src/features/toys.luau:180–282,329–350",
    "detail": "Connected seasonal toy. Requires the actual event object and availability; common confirmation gap. Reward collection not verified.",
    "risk": "none"
  },
  {
    "nav": "Toys",
    "group": "Beesmas",
    "id": "check_gingerbread_house",
    "label": "Check Gingerbread House",
    "status": "wired",
    "source": "src/tasks/main/toys.luau:258; src/features/gingerbread_house.luau:8–39",
    "detail": "Read-only playtime, construction and cooldown check plus estimated bears. Missing data returns an error; estimate not live-verified.",
    "risk": "none"
  },
  {
    "nav": "Toys",
    "group": "Memory Match",
    "id": "memorymatch_basic",
    "label": "Auto Memory Match",
    "status": "partial",
    "source": "src/tasks/main/toys.luau:57; src/features/toys.luau:351–357; src/tasks/main/menus.luau:53–104; src/features/memory_match.luau:157–305",
    "detail": "Toy start and shared minigame handler exist; timeout protections are present. The shared menu handler is not gated by each individual switch. Actual paid match outcome unverified.",
    "risk": "resource"
  },
  {
    "nav": "Toys",
    "group": "Memory Match",
    "id": "memorymatch_mega",
    "label": "Auto Mega Memory Match",
    "status": "partial",
    "source": "src/tasks/main/toys.luau:58; src/features/toys.luau:351–357; src/tasks/main/menus.luau:53–104; src/features/memory_match.luau:157–305",
    "detail": "Toy start and shared minigame handler exist; timeout protections are present. The shared menu handler is not gated by each individual switch. Actual paid match outcome unverified.",
    "risk": "resource"
  },
  {
    "nav": "Toys",
    "group": "Memory Match",
    "id": "memorymatch_night",
    "label": "Auto Night Memory Match",
    "status": "partial",
    "source": "src/tasks/main/toys.luau:59; src/features/toys.luau:351–357; src/tasks/main/menus.luau:53–104; src/features/memory_match.luau:157–305",
    "detail": "Toy start and shared minigame handler exist; timeout protections are present. The shared menu handler is not gated by each individual switch. Actual paid match outcome unverified.",
    "risk": "resource"
  },
  {
    "nav": "Toys",
    "group": "Memory Match",
    "id": "memorymatch_extreme",
    "label": "Auto Extreme Memory Match",
    "status": "partial",
    "source": "src/tasks/main/toys.luau:60; src/features/toys.luau:351–357; src/tasks/main/menus.luau:53–104; src/features/memory_match.luau:157–305",
    "detail": "Toy start and shared minigame handler exist; timeout protections are present. The shared menu handler is not gated by each individual switch. Actual paid match outcome unverified.",
    "risk": "resource"
  },
  {
    "nav": "Toys",
    "group": "Memory Match",
    "id": "memorymatch_winter",
    "label": "Auto Winter Memory Match",
    "status": "partial",
    "source": "src/tasks/main/toys.luau:61; src/features/toys.luau:351–357; src/tasks/main/menus.luau:53–104; src/features/memory_match.luau:157–305",
    "detail": "Toy start and shared minigame handler exist; timeout protections are present. The shared menu handler is not gated by each individual switch. Actual paid match outcome unverified. Seasonal display condition.",
    "risk": "resource"
  },
  {
    "nav": "Toys",
    "group": "Memory Match",
    "id": "memorymatch_bl_open",
    "label": "Configure Item Blacklist",
    "status": "partial",
    "source": "src/ui_config_actions/library.luau:59–61; src/ui_modals/memory_match.luau:73–145; src/features/memory_match.luau:45–105,242–265",
    "detail": "Modal, saved selection, reset/undo and blacklist reading exist. Blacklist guides known matching choices, not a guarantee of never selecting an excluded reward.",
    "risk": "none"
  },
  {
    "nav": "Toys",
    "group": "Gummy Beacon",
    "id": "gummy_beacon",
    "label": "Auto Gummy Beacon",
    "status": "stub",
    "source": "src/tasks/main/gummy_beacon.luau:1; src/tasks/setup.luau:47",
    "detail": "Task file contains only return nil.",
    "risk": "none"
  },
  {
    "nav": "Toys",
    "group": "Gummy Beacon",
    "id": "gummy_beacon_activate",
    "label": "Auto Activate",
    "status": "stub",
    "source": "src/tasks/main/toys.luau:66; src/tasks/main/gummy_beacon.luau:1",
    "detail": "Activation entry is commented out and no active task implements it.",
    "risk": "resource"
  },
  {
    "nav": "Toys",
    "group": "Gummy Beacon",
    "id": "gummy_beacon_fields_bl",
    "label": "Allowed Fields",
    "status": "stub",
    "source": "src/library/features/multi_selection.luau:7; src/tasks/main/gummy_beacon.luau:1",
    "detail": "List and reset/undo exist as UI state but there is no Gummy Beacon consumer.",
    "risk": "none"
  },
  {
    "nav": "Field Boosts",
    "group": "Boosters",
    "id": "boosters_enabled",
    "label": "Auto Boosters",
    "status": "partial",
    "source": "src/tasks/main/boosters.luau:15–114; src/tasks/main/field_boost.luau:7–23",
    "detail": "Both machine/item handling and field selection are wired. General toy outcome gap; real effect unverified.",
    "risk": "resource"
  },
  {
    "nav": "Field Boosts",
    "group": "Boosters",
    "id": "boosters_required",
    "label": "Require Field Booster",
    "status": "partial",
    "source": "src/tasks/main/boosters.luau:45–67",
    "detail": "Implemented as a recent machine-use check; that observation is not restricted to the currently allowed machine list.",
    "risk": "none"
  },
  {
    "nav": "Field Boosts",
    "group": "Boosters",
    "id": "boosters_fields_bl",
    "label": "Allowed Fields",
    "status": "wired",
    "source": "src/features/boost_field.luau:5–25",
    "detail": "Consumed by field selection; availability and expiry considered.",
    "risk": "none"
  },
  {
    "nav": "Field Boosts",
    "group": "Boosters",
    "id": "boosters_allowed",
    "label": "Allowed Boosters",
    "status": "wired",
    "source": "src/tasks/main/boosters.luau:40–84",
    "detail": "Seven choices consumed by task; selection is not an execution confirmation.",
    "risk": "resource"
  },
  {
    "nav": "Field Boosts",
    "group": "Boosters",
    "id": "boosters_min",
    "label": "Minimum Field Boost To Farm",
    "status": "wired",
    "source": "src/tasks/main/field_boost.luau:11–17; src/tasks/main/boosters.luau:41",
    "detail": "Used for choosing a sufficiently boosted field.",
    "risk": "none"
  },
  {
    "nav": "Field Boosts",
    "group": "Boosters",
    "id": "boosters_wanted",
    "label": "Wanted Field Boost",
    "status": "wired",
    "source": "src/tasks/main/boosters.luau:41–44",
    "detail": "Target threshold is used, not lower than the minimum.",
    "risk": "none"
  },
  {
    "nav": "Field Boosts",
    "group": "Boosters",
    "id": "boosters_dice_time",
    "label": "Min Time Left To Roll Dice",
    "status": "wired",
    "source": "src/tasks/main/boosters.luau:69–76",
    "detail": "Used as a time condition for dice.",
    "risk": "none"
  },
  {
    "nav": "Field Boosts",
    "group": "Boosters",
    "id": "boosters_dice_limit",
    "label": "Dice Limit",
    "status": "wired",
    "source": "src/tasks/main/boosters.luau:11,77–101",
    "detail": "Session limit counts attempted uses conservatively; 0 disables spending; pending timeout blocks more attempts until toggle.",
    "risk": "resource"
  },
  {
    "nav": "Field Boosts",
    "group": "Boosters",
    "id": "boosters_glitter_limit",
    "label": "Glitter Limit",
    "status": "wired",
    "source": "src/tasks/main/boosters.luau:11,77–101",
    "detail": "Independent session limit counts attempted uses; 0 disables spending.",
    "risk": "resource"
  },
  {
    "nav": "Field Boosts",
    "group": "Wind Shrine",
    "id": "windshrine",
    "label": "Auto Wind Shrine",
    "status": "partial",
    "source": "src/tasks/main/toys.luau:64; src/features/wind_shrine.luau:39–65",
    "detail": "Donation branch, balance and cooldown checks exist. No per-session resource cap; actual donation unverified.",
    "risk": "resource"
  },
  {
    "nav": "Field Boosts",
    "group": "Wind Shrine",
    "id": "winds_farm",
    "label": "Farm Winds",
    "status": "partial",
    "source": "src/tasks/main/field_winds.luau:13–64; src/core/manager.luau:16,122; src/tasks/init.luau:124,171",
    "detail": "Field-selection logic exists, but the schema switch has no active enabling/cancellation binding. Task registration alone does not enable it.",
    "risk": "none"
  },
  {
    "nav": "Field Boosts",
    "group": "Wind Shrine",
    "id": "winds_fields_bl",
    "label": "Allowed Fields",
    "status": "partial",
    "source": "src/tasks/main/field_winds.luau:13–64; src/library/features/multi_selection.luau:7",
    "detail": "Parameter is read by the partially connected task; the control is not proof the task runs.",
    "risk": "none"
  },
  {
    "nav": "Field Boosts",
    "group": "Wind Shrine",
    "id": "windshrine_item",
    "label": "Item Name",
    "status": "wired",
    "source": "src/features/wind_shrine.luau:11–31; src/tasks/main/toys.luau:248–255",
    "detail": "Configured name is read and checked; invalid change produces notification.",
    "risk": "resource"
  },
  {
    "nav": "Field Boosts",
    "group": "Wind Shrine",
    "id": "windshrine_amount",
    "label": "Amount",
    "status": "wired",
    "source": "src/features/wind_shrine.luau:39–65; src/tasks/main/toys.luau:246",
    "detail": "Numeric amount participates in balance and cooldown conditions. No explicit session budget.",
    "risk": "resource"
  },
  {
    "nav": "Field Boosts",
    "group": "Wind Shrine",
    "id": "windshrine_check_favour",
    "label": "Check Favour",
    "status": "partial",
    "source": "src/tasks/main/toys.luau:257; src/features/wind_shrine.luau:67–71",
    "detail": "Read-only display is wired but missing data is shown as 0, indistinguishable from actual zero in this path.",
    "risk": "none"
  },
  {
    "nav": "Items",
    "group": "Stickers",
    "id": "stacker",
    "label": "Auto Sticker Stacker",
    "status": "wired",
    "source": "src/tasks/main/stacker.luau:46–123,143–176; src/features/stickers.luau:25–57,107–118",
    "detail": "Separate task, allowlist, protection checks, confirmation timeout and stop behavior are present. No actual spend confirmed.",
    "risk": "resource"
  },
  {
    "nav": "Items",
    "group": "Stickers",
    "id": "stacker_tickets",
    "label": "Use Tickets If No Sticker",
    "status": "wired",
    "source": "src/features/stickers.luau:53–55; src/tasks/main/stacker.luau:156",
    "detail": "Opt-in ticket fallback, balance check; no session ticket cap or reserve.",
    "risk": "resource"
  },
  {
    "nav": "Items",
    "group": "Stickers",
    "id": "sticker_stacker_open",
    "label": "Configure Stickers",
    "status": "wired",
    "source": "src/ui_config_actions/library.luau:67–69; src/ui_modals/schema/stickers.luau:4; src/features/stickers.luau:40–49",
    "detail": "Modal and selection consumer exist; selection uses defined eligible types.",
    "risk": "resource"
  },
  {
    "nav": "Items",
    "group": "Stickers",
    "id": "stacker_discard",
    "label": "Auto Discard Stickers",
    "status": "wired",
    "source": "src/tasks/main/stacker.luau:125–176; src/features/stickers.luau:80–105",
    "detail": "Separate irreversible branch with selected/unreserved/unplaced safeguards, confirmation tracking, and session disarming. Do not test by deleting valuables.",
    "risk": "irreversible"
  },
  {
    "nav": "Items",
    "group": "Stickers",
    "id": "sticker_discard_open",
    "label": "Configure Stickers (Discard)",
    "status": "wired",
    "source": "src/ui_config_actions/library.luau:71–73; src/ui_modals/schema/stickers.luau:5; src/tasks/main/stacker.luau:164–170",
    "detail": "Modal exists; changing selected types disarms discard for fresh confirmation.",
    "risk": "irreversible"
  },
  {
    "nav": "Items",
    "group": "Stickers",
    "id": "printer",
    "label": "Auto Sticker Printer",
    "status": "partial",
    "source": "src/tasks/main/toys.luau:63; src/features/toys.luau:100–110,122–130,301–315",
    "detail": "Handler exists; animation wait is not equivalent to confirmed inventory change. Selected egg order is not explicitly prioritized.",
    "risk": "resource"
  },
  {
    "nav": "Items",
    "group": "Stickers",
    "id": "printer_eggs",
    "label": "Egg Types",
    "status": "partial",
    "source": "src/features/toys.luau:100–110,301–315; src/tasks/main/toys.luau:245",
    "detail": "Ten selected types are recognized; first eligible entry is returned rather than a user-visible priority order.",
    "risk": "resource"
  },
  {
    "nav": "Items",
    "group": "Dapper Bear Shop",
    "id": "dapper",
    "label": "Auto Buy Beequips",
    "status": "stub",
    "source": "src/tasks/main/dapper_shop.luau:1; src/tasks/main/toys.luau:68",
    "detail": "Task file contains only return nil; shared shop entry is commented out.",
    "risk": "resource"
  },
  {
    "nav": "Items",
    "group": "Dapper Bear Shop",
    "id": "dapper_slots",
    "label": "Allowed Slots",
    "status": "stub",
    "source": "src/tasks/main/dapper_shop.luau:1; src/ui_schema/6.toys.luau:139",
    "detail": "Slider exists; no runtime consumer located.",
    "risk": "none"
  },
  {
    "nav": "Items",
    "group": "Dapper Bear Shop",
    "id": "bqs_buy_open",
    "label": "Beequips To Buy",
    "status": "stub",
    "source": "src/ui_schema/6.toys.luau:140; src/ui_config_actions/library.luau:1–82",
    "detail": "Button defined but no callback or corresponding modal found.",
    "risk": "none"
  },
  {
    "nav": "Items",
    "group": "Dapper Bear Shop",
    "id": "bq_del",
    "label": "Auto Delete Beequips",
    "status": "stub",
    "source": "src/tasks/main/dapper_shop.luau:1; src/ui_schema/6.toys.luau:142",
    "detail": "Toggle defined but no deletion handler found.",
    "risk": "irreversible"
  },
  {
    "nav": "Items",
    "group": "Dapper Bear Shop",
    "id": "bqs_del_open",
    "label": "Configure Delete",
    "status": "stub",
    "source": "src/ui_schema/6.toys.luau:143; src/ui_config_actions/library.luau:1–82",
    "detail": "Button defined but no callback or corresponding modal found.",
    "risk": "irreversible"
  },
  {
    "nav": "Items",
    "group": "Dapper Bear Shop",
    "id": "bq_real_pot",
    "label": "Show Real Potential",
    "status": "stub",
    "source": "src/ui_schema/6.toys.luau:145; src/tasks/main/dapper_shop.luau:1",
    "detail": "Switch defined; no presentation implementation linked to this setting.",
    "risk": "none"
  },
  {
    "nav": "Items",
    "group": "Dapper Bear Shop",
    "id": "bq_wax_predictor",
    "label": "Show Wax Predictor",
    "status": "stub",
    "source": "src/ui_schema/6.toys.luau:146; src/tasks/main/dapper_shop.luau:1",
    "detail": "Switch defined; no predictor implementation linked to this setting.",
    "risk": "none"
  },
  {
    "nav": "Crafting",
    "group": "Materials",
    "id": "materials",
    "label": "Auto Materials",
    "status": "partial",
    "source": "src/tasks/farm/materials.luau:8–25; src/features/materials.luau:93–173",
    "detail": "13 materials wired, but local usage time is updated without confirming spend. Context-specific logic can still apply when global configuration is off; no session budget.",
    "risk": "resource"
  },
  {
    "nav": "Crafting",
    "group": "Materials",
    "id": "materials_open",
    "label": "Configure Materials",
    "status": "wired",
    "source": "src/ui_config_actions/library.luau:63–65; src/ui_modals/schema/materials.luau:13–40; src/ui_modals/materials.luau:21–119",
    "detail": "Modal and 76 generated controls connected to shared material settings; all 13 types listed.",
    "risk": "none"
  },
  {
    "nav": "Crafting",
    "group": "Nectar Condenser",
    "id": "condenser",
    "label": "Auto Nectar Condenser",
    "status": "stub",
    "source": "src/tasks/main/nectar_condenser.luau:1; src/tasks/setup.luau:39",
    "detail": "Task file contains only return nil.",
    "risk": "resource"
  },
  {
    "nav": "Crafting",
    "group": "Nectar Condenser",
    "id": "condenser_nectars",
    "label": "Nectars",
    "status": "stub",
    "source": "src/tasks/main/nectar_condenser.luau:1; src/ui_schema/6.toys.luau:158",
    "detail": "Selection UI and reset/undo exist; no consumer for condensation.",
    "risk": "none"
  }
];
  controls.forEach(Object.freeze);
  Object.freeze(controls);
  const known = new Set(controls.map(row=>row.id));
  const outcomes = Object.freeze(["ui-observed","observed-ok","observed-failed","unavailable"]);
  const own = (o,k)=>Object.prototype.hasOwnProperty.call(o,k);
  function filter(query="",group="",status=""){
    const q=String(query).trim().toLowerCase();
    return controls.filter(r=>(!group||r.group===group)&&(!status||r.status===status)&&
      (!q||[r.id,r.label,r.group,r.nav,r.detail].some(s=>s.toLowerCase().includes(q))));
  }
  function record(previous,id,outcome,note){
    if(!known.has(id)) throw new Error("Unknown control");
    if(!previous||typeof previous!=="object"||Array.isArray(previous))
      throw new Error("Invalid observation map");
    if(outcome!=="unchecked"&&!outcomes.includes(outcome)) throw new Error("Invalid observation");
    if(typeof note!=="string"||note.length>500) throw new Error("Note must have at most 500 characters");
    const result={...previous};
    if(outcome==="unchecked") delete result[id];
    else{
      if(!note.trim()) throw new Error("Describe the observation");
      result[id]={outcome,note:note.trim()};
    }
    return result;
  }
  function report(observations){
    const summary={wired:0,partial:0,stub:0,unchecked:0,"ui-observed":0,"observed-ok":0,"observed-failed":0,unavailable:0};
    const rows=controls.map(c=>{
      summary[c.status]++;
      const observed=observations&&own(observations,c.id)?observations[c.id]:null;
      const verified=observed&&outcomes.includes(observed.outcome)&&typeof observed.note==="string"&&
        observed.note.trim()&&observed.note.length<=500;
      const outcome=verified?observed.outcome:"unchecked";
      summary[outcome]++;
      return {id:c.id,group:c.group,label:c.label,sourceStatus:c.status,
        observation:outcome,note:verified?observed.note.trim():"",
        sourceConflict:c.status==="stub"&&outcome==="observed-ok"};
    });
    return {revision,scope:"static source audit and user-entered observations only",summary,rows};
  }
  return Object.freeze({revision,controls,outcomes,filter,record,report});
});
