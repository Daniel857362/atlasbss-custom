-- Manual, session-only editor. Never reads game stats or invokes amulet actions.
local Compare = require("@s/features/combat_amulet_compare").Compare
local CreateModal = require("@s/library/elements/modal")
local Utils = require("@s/library/utils")

local MAX_ROWS = 8
local titles = { kb = "King Beetle", snail = "Shell", ant = "Ant" }
local outcomeText = {
	incomplete = "Incomplete: check each unique stat, units and numeric values.",
	candidate = "Candidate is better on the entered criteria. Decide manually.",
	current = "Current amulet is better on the entered criteria. Decide manually.",
	tradeoff = "Mixed advantages: compare the tradeoff manually.",
	equal = "Entered criteria are equal. Other effects may differ.",
}
local sessions = {}
local active

local function blank()
	return { name = "", unit = "", current = "", candidate = "", prefer = nil }
end

local function label(parent, name, text, height, order)
	local node = Instance.new("TextLabel")
	node.Name = name
	node.BackgroundTransparency = 1
	node.Font = Enum.Font.GothamMedium
	node.TextColor3 = Color3.new(1, 1, 1)
	node.TextSize = 13
	node.TextXAlignment = Enum.TextXAlignment.Left
	node.TextYAlignment = Enum.TextYAlignment.Center
	node.TextWrapped = true
	node.RichText = false
	node.Size = UDim2.new(1, -8, 0, height)
	node.LayoutOrder = order
	node.Text = text
	node.Parent = parent
	return node
end

local function button(parent, name, text, size, pos, order)
	local node = Instance.new("TextButton")
	node.Name = name
	node.BackgroundColor3 = Utils.ObjectColor
	node.BorderSizePixel = 0
	node.Font = Enum.Font.GothamBold
	node.TextColor3 = Color3.new(1, 1, 1)
	node.TextSize = 12
	node.TextWrapped = true
	node.RichText = false
	node.Size = size
	node.Position = pos
	node.LayoutOrder = order or 0
	node.Text = text
	Utils.AddCorner(node, 4)
	node.Parent = parent
	return node
end

local function input(parent, name, placeholder, initial, size, pos)
	local node = Instance.new("TextBox")
	node.Name = name
	node.BackgroundColor3 = Utils.ObjectColor
	node.BorderSizePixel = 0
	node.ClearTextOnFocus = false
	node.MultiLine = false
	node.Font = Enum.Font.GothamMedium
	node.TextSize = 12
	node.TextColor3 = Color3.new(1, 1, 1)
	node.PlaceholderColor3 = Color3.fromRGB(180, 180, 180)
	node.PlaceholderText = placeholder
	node.TextXAlignment = Enum.TextXAlignment.Left
	node.Text = initial
	node.Size = size
	node.Position = pos
	Utils.AddCorner(node, 4)
	Utils.AddPadding(node, { Left = 5, Right = 5 })
	node.Parent = parent
	return node
end

local function trim(value)
	return string.match(value, "^%s*(.-)%s*$") or ""
end

local function number(text)
	-- Accept dot or a single decimal comma; empty / malformed / non-finite are not zero.
	local raw = trim(text)
	if not string.find(raw, ".", 1, true) then
		local cleaned, count = string.gsub(raw, ",", ".")
		if count > 1 then
			return nil
		end
		raw = cleaned
	end
	if not string.match(raw, "^[+-]?%d+%.?%d*$") and not string.match(raw, "^[+-]?%.%d+$") then
		return nil
	end
	local n = tonumber(raw)
	if n == nil or n ~= n or math.abs(n) == math.huge then
		return nil
	end
	return n
end

local function prepare(rows)
	local values = {}
	if #rows == 0 then
		return nil
	end
	for _, row in rows do
		local name, unit = trim(row.name), trim(row.unit)
		local current, candidate = number(row.current), number(row.candidate)
		local nameLength, unitLength = utf8.len(name), utf8.len(unit)
		if
			name == ""
			or not nameLength
			or nameLength > 64
			or not unitLength
			or unitLength > 16
			or current == nil
			or candidate == nil
			or (row.prefer ~= "higher" and row.prefer ~= "lower")
		then
			return nil
		end
		table.insert(values, { name = name, unit = unit, current = current, candidate = candidate, prefer = row.prefer })
	end
	return values
end

return function(library, kind)
	if titles[kind] == nil then
		return
	end
	if active then
		local previous = active
		local same = previous.kind == kind
		active = nil
		previous.instance:Destroy()
		if same then
			return
		end
	end
	if sessions[kind] == nil then
		sessions[kind] = { blank() }
	end

	local rows = sessions[kind]
	local modal = CreateModal(library.Screen, library.Main, titles[kind] .. " Amulet (Manual)", Vector2.new(320, 230))
	local view = { instance = modal.Instance, kind = kind }
	active = view
	modal.Instance.Destroying:Once(function()
		if active == view then
			active = nil
		end
	end)
	local box = modal.Box
	box.TextBox:Destroy()

	label(box, "ManualNotice", "Manual only • session draft • no auto keep or replace.", 34, 1)
	label(box, "Instructions", "Enter matching stats for both amulets. Use % or the same unit; leave unit blank only when unitless.", 50, 2)
	local confirm = button(box, "ConfirmComplete", "☐ Same type, all relevant effects reviewed", UDim2.new(1, -8, 0, 36), UDim2.new(), 3)
	local add = button(box, "AddStat", "Add stat", UDim2.new(1, -8, 0, 28), UDim2.new(), 4)
	local compare = button(box, "Compare", "Compare entered stats", UDim2.new(1, -8, 0, 28), UDim2.new(), MAX_ROWS + 6)
	local report = label(box, "Result", "Enter the stats to compare.", 60, MAX_ROWS + 7)

	local confirmed = false
	local entries = {}
	local function live()
		return active == view
	end

	local function refreshConfirm()
		confirm.Text = (if confirmed then "✓ " else "☐ ") .. "Same type, all relevant effects reviewed"
	end

	local function clearVerdicts()
		for _, entry in entries do
			entry.verdict.Text = ""
		end
	end

	local function invalidate()
		clearVerdicts()
		confirmed = false
		refreshConfirm()
		report.Text = "Edited. Review the values and compare again."
	end

	local function refreshRows()
		for i, row in rows do
			local entry = entries[row]
			entry.frame.Name = "Stat" .. tostring(i)
			entry.frame.LayoutOrder = 4 + i
		end
		add.Text = if #rows >= MAX_ROWS then "8 stat limit reached" else "Add stat"
	end

	local function createRow(row)
		local frame = Instance.new("Frame")
		frame.BackgroundTransparency = 1
		frame.Size = UDim2.new(1, -8, 0, 102)
		local entry = { frame = frame }
		entries[row] = entry
		entry.verdict = label(frame, "StatVerdict", "", 16, 0)
		entry.verdict.Position = UDim2.fromOffset(0, 86)

		local function field(key, placeholder, x, y, width)
			local f = input(frame, key, placeholder, row[key], UDim2.new(width, -2, 0, 24), UDim2.new(x, 0, 0, y))
			f:GetPropertyChangedSignal("Text"):Connect(function()
				if live() and entries[row] == entry then
					row[key] = f.Text
					invalidate()
				end
			end)
		end

		field("name", "Stat name", 0, 0, 0.66)
		field("unit", "Unit (e.g. %)", 0.66, 0, 0.34)
		field("current", "Current", 0, 28, 0.5)
		field("candidate", "Candidate", 0.5, 28, 0.5)

		local prefer = button(frame, "Preference", "", UDim2.new(0.66, -2, 0, 26), UDim2.new(0, 0, 0, 56))
		local function showPreference()
			prefer.Text = if row.prefer == "higher" then "Higher is better" elseif row.prefer == "lower" then "Lower is better" else "Choose direction"
		end
		showPreference()
		prefer.Activated:Connect(function()
			if live() and entries[row] == entry then
				row.prefer = if row.prefer == "higher" then "lower" elseif row.prefer == "lower" then nil else "higher"
				showPreference()
				invalidate()
			end
		end)
		local remove = button(frame, "Remove", "Remove", UDim2.new(0.34, -2, 0, 26), UDim2.new(0.66, 0, 0, 56))
		remove.Activated:Connect(function()
			if not live() or entries[row] ~= entry then
				return
			end
			local index = table.find(rows, row)
			if index then
				table.remove(rows, index)
			end
			entries[row] = nil
			frame:Destroy()
			refreshRows()
			invalidate()
		end)
		frame.Parent = box
	end

	for _, row in rows do
		createRow(row)
	end
	refreshRows()

	confirm.Activated:Connect(function()
		if live() then
			confirmed = not confirmed
			clearVerdicts()
			refreshConfirm()
			report.Text = if confirmed then "Ready for manual comparison." else "Review all effects before comparison."
		end
	end)
	add.Activated:Connect(function()
		if live() and #rows < MAX_ROWS then
			local row = blank()
			table.insert(rows, row)
			createRow(row)
			refreshRows()
			invalidate()
		end
	end)
	compare.Activated:Connect(function()
		if not live() then
			return
		end
		if not confirmed then
			report.Text = "Confirm the same amulet type and review all relevant effects first."
			return
		end
		local inputRows = prepare(rows)
		if inputRows == nil then
			report.Text = outcomeText.incomplete
			return
		end
		clearVerdicts()
		local ok, result = pcall(Compare, inputRows)
		local outcome = if ok and type(result) == "table" then result.outcome else "incomplete"
		report.Text = outcomeText[outcome] or outcomeText.incomplete
		if outcomeText[outcome] and outcome ~= "incomplete" and type(result.stats) == "table" and #result.stats == #rows then
			local messages = { improved = "Candidate preferred on this stat", worse = "Current preferred on this stat", equal = "Equal" }
			for i, row in rows do
				local stat = result.stats[i]
				if type(stat) == "table" then
					entries[row].verdict.Text = messages[stat.verdict] or ""
				end
			end
		end
	end)
end