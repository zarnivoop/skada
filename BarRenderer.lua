--[[
	Custom bar display.

	This renderer deliberately does not use SpecializedLibBars. It owns its
	window shell, row pool, column layout, scrolling and title bar.
]]

local _, Skada = ...
local L = LibStub("AceLocale-3.0"):GetLocale("Skada", true)
local media = LibStub("LibSharedMedia-3.0")
local libwindow = LibStub("LibWindow-1.1")

local mod = Skada:NewModule("BarRenderer")
mod.name = L["Bar display"]
mod.description = L["Bar display is the normal bar window used by most damage meters. It can be extensively styled."]
Skada:AddDisplaySystem("bar", mod)

local pairs, ipairs, type = pairs, ipairs, type
local table_sort = table.sort
local max, min, floor = math.max, math.min, math.floor
local stopAnimator

local COLUMN_WIDTH = 64
local COLUMN_GAP = 6
local COLUMN_RIGHT_PAD = 4
local SMOOTH_TAU = 0.10
local SPARK_PERIOD = 1.8

local SCHOOL_COLORS = {
	[1] = { r = 1.00, g = 0.82, b = 0.17 },
	[2] = { r = 0.96, g = 0.91, b = 0.11 },
	[4] = { r = 0.89, g = 0.33, b = 0.10 },
	[8] = { r = 0.31, g = 0.81, b = 0.19 },
	[16] = { r = 0.40, g = 0.86, b = 0.96 },
	[32] = { r = 0.61, g = 0.39, b = 0.76 },
	[64] = { r = 0.92, g = 0.47, b = 0.88 },
}

local SPELL_COLORS = {
	{ r = 0.35, g = 0.55, b = 0.85 },
	{ r = 0.80, g = 0.48, b = 0.35 },
	{ r = 0.42, g = 0.72, b = 0.52 },
	{ r = 0.72, g = 0.62, b = 0.32 },
	{ r = 0.62, g = 0.48, b = 0.80 },
	{ r = 0.32, g = 0.68, b = 0.72 },
}

local classIconCoords = {}
for class, coords in pairs(CLASS_ICON_TCOORDS or {}) do
	local l, r, t, b = unpack(coords)
	local adj = 0.02
	classIconCoords[class] = { l + adj, r - adj, t + adj, b - adj }
end

local roleIconCoords = {
	DAMAGER = { 0.3125, 0.63, 0.3125, 0.63 },
	HEALER = { 0.3125, 0.63, 0.015625, 0.3125 },
	TANK = { 0, 0.296875, 0.3125, 0.63 },
	LEADER = { 0, 0.296875, 0.015625, 0.3125 },
}

local function snapPixels(value, scale)
	if not value then return 0 end
	if not scale or scale <= 0 then scale = 1 end
	return floor(value * scale + 0.5) / scale
end

local function srgbToLinear(value)
	value = value or 0
	if value <= 0 then return 0 end
	return value ^ 2.2
end

local function visibleRowCount(frame)
	local spacing = frame.rowSpacing or 1
	local step = (frame.rowHeight or 22) + spacing
	return max(1, floor(((frame:GetHeight() or 0) + spacing + 0.5) / step))
end

local function splitStickyRows(win, dataset)
	local sticky, scroll = {}, {}
	local metadata = win.metadata
	if metadata and (metadata.is_modelist or metadata.is_setlist) then
		for i = 1, #dataset do
			local data = dataset[i]
			if type(data) == "table" and data.id then scroll[#scroll + 1] = data end
		end
		return sticky, scroll
	end
	local totalRow
	for i = 1, #dataset do
		local data = dataset[i]
		if type(data) == "table" and data.id then
			local id = data.id
			if win.db.stickytotal ~= false and not issecretvalue(id) and id == "total" then
				totalRow = data
			else
				scroll[#scroll + 1] = data
			end
		end
	end
	if totalRow then sticky[1] = totalRow end
	return sticky, scroll
end

local function getRenderDataset(win, applySort)
	local dataset = win.dataset or {}
	if applySort and win.metadata.showspots then
		table_sort(dataset, Skada.value_sort)
	end
	return dataset
end

local function lastValidDatasetIndex(dataset)
	for i = #dataset, 1, -1 do
		local data = dataset[i]
		if type(data) == "table" then
			local id = data.id
			if issecretvalue(id) or id then return i end
		end
	end
	return 0
end

local function mediaStatusbar(key)
	if not key or key == "None" then return "Interface\\Buttons\\WHITE8X8" end
	return media:Fetch("statusbar", key) or "Interface\\Buttons\\WHITE8X8"
end

local function mediaBackground(key)
	if not key or key == "None" then return "Interface\\Buttons\\WHITE8X8" end
	return media:Fetch("background", key) or "Interface\\Buttons\\WHITE8X8"
end

local function fontPath(key, fallback)
	return media:Fetch("font", key) or media:Fetch("font", fallback) or "Fonts\\FRIZQT__.TTF"
end

local function plain(value)
	return type(value) == "string" and not issecretvalue(value) and value ~= ""
end

local function secretKey(value)
	if issecretvalue(value) then return "secret" end
	return tostring(value)
end

local function applyShadow(fs, enabled)
	if not fs then return end
	if enabled then
		fs:SetShadowOffset(1, -1)
		fs:SetShadowColor(0, 0, 0, 0.85)
	else
		fs:SetShadowOffset(0, 0)
	end
end

local function columnRightOffset(slot)
	return COLUMN_RIGHT_PAD + (3 - slot) * (COLUMN_WIDTH + COLUMN_GAP)
end

local function buildColumnSpec(win, force)
	local disabled = Skada.db and Skada.db.profile and Skada.db.profile.disablecolumns
	if disabled and not force then return {} end
	local mode = win.selectedmode
	local columns = mode and mode.metadata and mode.metadata.columns
	local custom = mode and mode.metadata and mode.metadata.columnSpec
	if type(custom) == "table" then
		local spec = {}
		for i = 1, #custom do
			local entry = custom[i]
			if type(entry) == "table" and entry.label and entry.value then
				spec[#spec + 1] = { label = entry.label, value = entry.value, slot = entry.slot or i }
			end
		end
		return spec
	end
	if type(columns) ~= "table" then return {} end
	local secret = win.metadata and win.metadata.wasSecretValues
	local width = win.bargroup and win.bargroup:GetWidth() or 0
	local p = win.db
	if not width or width < 1 then width = win.db.barwidth or 470 end
	local spec = {}
	if columns.Damage then
		spec[#spec + 1] = { label = "DMG", value = "valueText1", slot = 1 }
	elseif columns.Healing then
		spec[#spec + 1] = { label = "HEAL", value = "valueText1", slot = 1 }
	elseif columns.Absorbs then
		spec[#spec + 1] = { label = "ABS", value = "valueText1", slot = 1 }
	elseif columns.Avoidable then
		spec[#spec + 1] = { label = "AVOID", value = "valueText1", slot = 1 }
	elseif columns.EnemyDamage then
		spec[#spec + 1] = { label = "ENEMY", value = "valueText1", slot = 1 }
	end
	if (force or width >= 300) then
		if columns.DPS then
			spec[#spec + 1] = { label = "DPS", value = "valueText2", slot = 2 }
		elseif columns.HPS then
			spec[#spec + 1] = { label = "HPS", value = "valueText2", slot = 2 }
		elseif columns.DTPS then
			spec[#spec + 1] = { label = "DTPS", value = "valueText2", slot = 2 }
		elseif columns.AbsorbRate then
			spec[#spec + 1] = { label = "APS", value = "valueText2", slot = 2 }
		elseif columns.AvoidableRate then
			spec[#spec + 1] = { label = "ADPS", value = "valueText2", slot = 2 }
		elseif columns.EnemyRate then
			spec[#spec + 1] = { label = "DPS", value = "valueText2", slot = 2 }
		end
	end
	if (force or width >= 400) and (not secret or (win.metadata and win.metadata.percentAvailable)) and columns.Percent then
		spec[#spec + 1] = { label = "%", value = "valueText3", slot = 3 }
	end
	return spec
end

local function savePosition(frame)
	local win = frame and frame.win
	local db = win and win.db
	if not db then return end
	local parent = frame:GetParent() or UIParent
	local parentHeight = parent:GetHeight()
	local left, top = frame:GetLeft(), frame:GetTop()
	if not parentHeight or parentHeight <= 0 or not left or not top then return end
	local scale = frame:GetScale() or 1
	db.x = left * scale
	db.y = top * scale - parentHeight
	db.point = "TOPLEFT"
end

local function getBarColor(data, win, p)
	local color = data.color
	if not issecretvalue(color) and color then
		return color.r, color.g, color.b, color.a or 1
	end
	if not issecretvalue(data.spellschool) and data.spellschool and p.spellschoolcolors then
		local color = SCHOOL_COLORS[data.spellschool]
		if color then return color.r, color.g, color.b, 1 end
	end
	if not issecretvalue(data.class) and data.class and p.classcolorbars then
		local color = Skada.classcolors[data.class]
		if color then
			local r, g, b, a = color.r, color.g, color.b, color.a or 1
			local mix, amount = p.classcolormix, p.classcolormixamount
			if mix and amount and amount > 0 then
				r = r * (1 - amount) + mix.r * amount
				g = g * (1 - amount) + mix.g * amount
				b = b * (1 - amount) + mix.b * amount
			end
			return r, g, b, a
		end
	end
	if win.metadata and win.metadata.isspelllist then
		local order = tonumber(data.order) or 1
		local color = SPELL_COLORS[((order - 1) % #SPELL_COLORS) + 1]
		return color.r, color.g, color.b, 1
	end
	local color = p.barcolor
	return color.r, color.g, color.b, color.a or 1
end

local function setTextIfChanged(fs, text, secret)
	if not fs then return end
	if secret then
		fs._skadaText = nil
		fs:SetText(text)
		return
	end
	local current = fs:GetText()
	if fs._skadaText ~= text or (not issecretvalue(current) and current ~= text) then
		fs._skadaText = text
		fs:SetText(text)
	end
end

local function ensureColumn(row, index)
	local fs = row.columns[index]
	if not fs then
		fs = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		fs:SetJustifyH("RIGHT")
		fs:SetJustifyV("MIDDLE")
		fs:SetWordWrap(false)
		row.columns[index] = fs
	end
	return fs
end

local function singleValueText(data, spec)
	local function combine(primary, parts)
		if primary == nil then return nil end
		if #parts == 0 then return primary end
		local fmt
		if #parts == 1 then
			fmt = "%s (%s)"
		else
			fmt = "%s (%s, %s)"
		end
		local ok, text = pcall(string.format, fmt, primary, parts[1], parts[2])
		if ok then return text end
		return primary
	end

	if not spec or #spec == 0 then
		if data.valuetext ~= nil then return data.valuetext end
		local primary = data.valueText1
		if primary == nil then return nil end
		local parts = {}
		for i = 2, 3 do
			local value = data["valueText" .. i]
			if value ~= nil then parts[#parts + 1] = value end
		end
		return combine(primary, parts)
	end
	local primary = data[spec[1].value]
	if primary == nil then return nil end
	local parts = {}
	for i = 2, #spec do
		local value = data[spec[i].value]
		if value ~= nil then parts[#parts + 1] = value end
	end
	return combine(primary, parts)
end

local function layoutRowIcon(row, p)
	local offset = 2
	local size = 0
	if row.icon and row.icon:IsShown() then
		local height = row:GetHeight() or 22
		local pad = p.iconpadding or 0
		size = height * ((p.iconscale or 100) / 100)
		if pad > 0 then size = min(size, height - pad) end
		row.icon:SetSize(size, size)
		row.icon:ClearAllPoints()
		row.icon:SetPoint("LEFT", row, "LEFT", pad, 0)
		offset = pad + size + 2 + pad
	end
	if row.iconSize ~= size or row._iconOffset ~= offset then
		row._specKey = nil
	end
	row.iconSize = size
	row._iconOffset = offset
end

local function layoutRowText(row, frame, spec, p, hasIcon)
	local font = frame._fontPath or "Fonts\\FRIZQT__.TTF"
	local size = frame._fontSize or 13
	local flags = frame._fontFlags or ""
	row.label:SetFont(font, size, flags)
	for i = 1, 3 do
		local fs = row.columns[i]
		if fs then fs:SetFont(font, size, flags) end
	end
	local firstSlot = 4 - #spec
	for i = 1, #spec do
		local slot = firstSlot + i - 1
		local fs = ensureColumn(row, slot)
		fs:SetFont(font, size, flags)
		fs:ClearAllPoints()
		fs:SetPoint("RIGHT", row, "RIGHT", -columnRightOffset(slot), 0)
		fs:SetWidth(COLUMN_WIDTH)
		fs:SetJustifyH("RIGHT")
		fs:Show()
	end
	for i = 1, 3 do
		local fs = row.columns[i]
		if fs and not (i >= firstSlot and i < firstSlot + #spec) then
			fs:Hide()
		end
	end
	local iconOffset = row._iconOffset or 2
	row.label:ClearAllPoints()
	row.label:SetPoint("LEFT", row, "LEFT", iconOffset, 0)
	if #spec > 0 then
		row.label:SetPoint("RIGHT", row.columns[firstSlot], "LEFT", -2, 0)
	else
		row.label:SetPoint("RIGHT", row, "RIGHT", -2, 0)
	end
	row.label:SetJustifyH("LEFT")
	row._firstVisible = firstSlot
end

local function createRow(frame)
	local row = CreateFrame("Frame", nil, frame)
	row:SetHeight(frame.rowHeight or 22)
	row.bg = row:CreateTexture(nil, "BACKGROUND")
	row.bg:SetAllPoints()
	row.selfOverlay = row:CreateTexture(nil, "ARTWORK")
	row.selfOverlay:SetAllPoints()
	row.selfOverlay:Hide()
	row.fill = row:CreateTexture(nil, "ARTWORK")
	row.fill:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
	row.fill:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
	row.fill:SetTexture(frame._barTexture or "Interface\\Buttons\\WHITE8X8")
	row.fill:SetVertexColor(0.3, 0.5, 0.8, 1)
	row.overfill = row:CreateTexture(nil, "ARTWORK")
	row.overfill:SetTexture(frame._barTexture or "Interface\\Buttons\\WHITE8X8")
	row.overfill:SetVertexColor(0.9, 0.2, 0.15, 0.65)
	row.overfill:Hide()
	row.hover = row:CreateTexture(nil, "ARTWORK")
	row.hover:SetAllPoints()
	row.hover:SetColorTexture(1, 1, 1, 0.075)
	row.hover:Hide()
	row.icon = row:CreateTexture(nil, "OVERLAY")
	row.icon:SetSize(22, 22)
	row.icon:Hide()
	row.iconFrame = CreateFrame("Frame", nil, row)
	row.iconFrame:SetAllPoints(row.icon)
	row.iconFrame:EnableMouse(false)
	row.label = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	row.label:SetWordWrap(false)
	row.label:SetFont(frame._fontPath or "Fonts\\FRIZQT__.TTF", frame._fontSize or 13, frame._fontFlags or "")
	row.label:SetJustifyV("MIDDLE")
	row.columns = {}
	row.separator = row:CreateTexture(nil, "OVERLAY")
	row.separator:SetHeight(1)
	row.separator:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
	row.separator:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 0)
	row.separator:Hide()
	row.pinMark = row:CreateTexture(nil, "OVERLAY")
	row.pinMark:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
	row.pinMark:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
	row.pinMark:SetWidth(2)
	row.pinMark:SetColorTexture(0.55, 0.92, 1.00, 0.9)
	row.pinMark:Hide()
	row:EnableMouse(true)
	return row
end

local applyHeaderVisibility

applyHeaderVisibility = function(frame)
	local header = frame.header
	if not header then return end
	local p = frame.win and frame.win.db
	local hide = frame._titleHover or (p and p.hoverbuttons == false)
	header:SetShown((frame._headerShown and not hide) and true or false)
end

local function setButtonsOpacity(frame, alpha)
	if frame.SetButtonsOpacity then
		frame:SetButtonsOpacity(alpha)
	else
		for _, button in ipairs(frame.buttons or {}) do button:SetAlpha(alpha) end
	end
end

local function updateTitleHover(frame)
	local over = frame.button and frame.button:IsMouseOver()
	if not over and frame.header and frame.header:IsShown() and frame.header:IsMouseOver() then
		over = true
	end
	if not over then
		for _, b in ipairs(frame.buttons or {}) do
			if b:IsShown() and b:IsMouseOver() then
				over = true
				break
			end
		end
	end
	if not over and frame.displayToggle and frame.displayToggle:IsMouseOver() then
		over = true
	end
	frame._titleHover = over and true or false
	local p = frame.win and frame.win.db
	setButtonsOpacity(frame, (p and p.hoverbuttons ~= false) and (over and 1 or 0) or 0.25)
	applyHeaderVisibility(frame)
end

local function createActionButton(frame, title, key, texture, onClick)
	local b = CreateFrame("Button", nil, frame.button)
	b:SetSize(15, 15)
	b:SetNormalTexture(texture)
	b:SetHighlightTexture(texture, "ADD")
	b:SetAlpha(0.25)
	b:SetScript("OnClick", onClick)
	frame.buttons[#frame.buttons + 1] = b
	b.title = title
	b.key = key
	return b
end

local function applyTitleAndActions(win, frame, p)
	local button = frame.button
	local fontName = "SkadaBarTitle" .. (win.db.name or "window")
	local titleFont = _G[fontName]
	if not titleFont then
		titleFont = CreateFont(fontName)
	end
	titleFont:SetFont(fontPath(p.title.font, "Cinzel"), p.title.fontsize or 13, p.title.fontflags or "")
	titleFont:SetTextColor(p.title.textcolor.r, p.title.textcolor.g, p.title.textcolor.b, p.title.textcolor.a or 1)
	button:SetNormalFontObject(titleFont)

	button:SetHeight(p.title.height or 30)
	if not button.skadaBackground then
		button.skadaBackground = button:CreateTexture(nil, "ARTWORK")
		button.skadaBackground:SetAllPoints(button)
	end
	local titleBg = button.skadaBackground
	local c1, c2 = p.title.color, p.title.color2 or p.title.color
	titleBg:SetColorTexture(1, 1, 1, 1)
	titleBg:SetGradient("HORIZONTAL",
		CreateColor(srgbToLinear(c1.r), srgbToLinear(c1.g), srgbToLinear(c1.b), c1.a or 1),
		CreateColor(srgbToLinear(c2.r), srgbToLinear(c2.g), srgbToLinear(c2.b), c2.a or 1))
	Skada:ApplyBorder(button, p.title.bordertexture, p.title.bordercolor, p.title.borderthickness)

	local fs = button:GetFontString()
	if fs then
		local align = p.title.textalign or "LEFT"
		local buttonSize = p.buttonsize or 15
		local buttonSpacing = p.buttonspacing or 6
		local leftPad = max((p.title.paddingleft or 10) + 14, 24)
		local rightPad = p.title.paddingright or p.buttonpaddingright or 10
		for _, b in ipairs(frame.buttons or {}) do
			if b:IsShown() then rightPad = rightPad + buttonSize + buttonSpacing end
		end
		local available = max(80, (button:GetWidth() or 300) - leftPad - rightPad)
		fs:SetWidth(available)
		fs:SetJustifyH(align)
		fs:SetJustifyV("MIDDLE")
		fs:ClearAllPoints()
		if align == "CENTER" then
			fs:SetPoint("LEFT", button, "LEFT", leftPad, 0)
		elseif align == "RIGHT" then
			fs:SetPoint("RIGHT", button, "RIGHT", -rightPad, 0)
		else
			fs:SetPoint("LEFT", button, "LEFT", leftPad, 0)
		end
		applyShadow(fs, p.textshadow)
	end

	local size = p.buttonsize or 15
	local spacing = p.buttonspacing or 6
	local right = p.buttonpaddingright or 10
	local previous
	for _, b in ipairs(frame.buttons) do
		local setting = p.buttons and b.key and p.buttons[b.key]
		if setting ~= nil then b:SetShown(setting and true or false) end
		if b:IsShown() then
			b:SetSize(size, size)
			b:ClearAllPoints()
			if previous then
				b:SetPoint("RIGHT", previous, "LEFT", -spacing, 0)
			else
				b:SetPoint("RIGHT", button, "RIGHT", -right, 0)
			end
			previous = b
		end
	end
	local alpha = (p.hoverbuttons ~= false) and (frame._titleHover and 1 or 0) or 0.25
	setButtonsOpacity(frame, alpha)
	updateTitleHover(frame)
end

local LENS_ORDER = { "rank", "compare", "timeline", "ledger" }
local LENS_LABEL = {
	rank = "Rank",
	compare = "Compare",
	timeline = "Timeline",
	ledger = "Ledger",
}

local function findModeByName(name)
	for _, mode in ipairs(Skada:GetModes()) do
		if mode:GetName() == name then return mode end
	end
	return nil
end

local function setLensActive(frame, key)
	if not frame or not frame.lens then return end
	for _, lensKey in ipairs(LENS_ORDER) do
		local button = frame.lens.buttons[lensKey]
		if button then
			local active = lensKey == key
			button._active = active
			if button.text then button.text:SetTextColor(active and 0.92 or 0.51, active and 1.00 or 0.67, active and 1.00 or 0.73, active and 1 or 0.8) end
			if button.activeBg then button.activeBg:SetShown(active) end
			if button.line then button.line:SetShown(active) end
		end
	end
end

local function switchLens(win, key)
	if not win or not win.db or win.db.showlenses ~= true then return end
	local frame = win.bargroup
	if key == "rank" then
		local mode = win._lensRankMode
		if not mode then
			mode = win.selectedmode or findModeByName(L["Damage"])
		end
		if mode then win:DisplayMode(mode) end
		win._lens = "rank"
	elseif key == "compare" then
		if win.selectedmode and win.selectedmode:GetName() ~= L["Compare"] then
			win._lensRankMode = win.selectedmode
		end
		local mode = findModeByName(L["Compare"])
		if not mode then return end
		win:DisplayMode(mode)
		win._lens = "compare"
	elseif key == "timeline" then
		if win.selectedmode and win.selectedmode:GetName() ~= L["Compare"] then
			win._lensRankMode = win.selectedmode
		end
		win:DisplaySets()
		win._lens = "timeline"
	elseif key == "ledger" then
		win._lens = "ledger"
		win:SwitchDisplay("ledger")
		return
	end
	setLensActive(frame, win._lens or "rank")
end

local function startLensPeek(frame)
	if frame._peek then return end
	local win = frame.win
	if not win or InCombatLockdown() then return end
	local compare = findModeByName(L["Compare"])
	if not compare or win.selectedmode == compare then return end
	frame._peek = { lens = win._lens or "rank", mode = win.selectedmode }
	win:DisplayMode(compare)
	win._lens = "compare"
	setLensActive(frame, "compare")
end

local function stopLensPeek(frame)
	local peek = frame._peek
	if not peek then return end
	frame._peek = nil
	local win = frame.win
	if not win then return end
	if peek.mode then
		win:DisplayMode(peek.mode)
	elseif peek.lens == "timeline" then
		win:DisplaySets()
	end
	win._lens = peek.lens
	setLensActive(frame, peek.lens)
end

local function updateLensPeek(frame)
	local lens = frame.lens
	if not lens or not lens:IsShown() or not lens.buttons.compare then return end
	local hover = lens.buttons.compare:IsMouseOver()
	if frame._peek then
		if not IsAltKeyDown() or not hover or InCombatLockdown() then
			stopLensPeek(frame)
		end
	elseif hover and IsAltKeyDown() and not InCombatLockdown() then
		startLensPeek(frame)
	end
end

local function createLensBar(frame, win)
	local lens = CreateFrame("Frame", nil, frame, "BackdropTemplate")
	lens:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", 0, 0)
	lens:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", 0, 0)
	lens:SetHeight(30)
	lens:SetFrameLevel((frame:GetFrameLevel() or 1) + 4)
	lens.buttons = {}
	local previous
	for _, key in ipairs(LENS_ORDER) do
		local button = CreateFrame("Button", nil, lens)
		button:SetHeight(30)
		button:SetWidth(82)
		if previous then
			button:SetPoint("LEFT", previous, "RIGHT", 0, 0)
		else
			button:SetPoint("LEFT", lens, "LEFT", 8, 0)
		end
		button.activeBg = button:CreateTexture(nil, "BACKGROUND")
		button.activeBg:SetAllPoints()
		button.activeBg:SetColorTexture(0.35, 0.78, 0.90, 0.10)
		button.activeBg:Hide()
		button.text = button:CreateFontString(nil, "OVERLAY")
		button.text:SetFont(fontPath(win.db and win.db.title and win.db.title.font or "Cinzel", "Cinzel"), 11, "")
		button.text:SetPoint("CENTER", button, "CENTER", 0, 1)
		button.text:SetText(L[LENS_LABEL[key]] or LENS_LABEL[key])
		button.line = button:CreateTexture(nil, "ARTWORK")
		button.line:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 8, 0)
		button.line:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -8, 0)
		button.line:SetHeight(2)
		button.line:SetColorTexture(0.55, 0.92, 1.00, 0.85)
		button.line:Hide()
		button:SetScript("OnClick", function()
			if key == "compare" and IsAltKeyDown() then
				return
			end
			switchLens(win, key)
		end)
		button:SetScript("OnEnter", function(self)
			self.text:SetTextColor(0.92, 1.00, 1.00, 1)
			if key == "compare" then
				GameTooltip:SetOwner(self, "ANCHOR_TOP")
				GameTooltip:ClearLines()
				GameTooltip:AddLine(L["Hold Alt to peek at Compare"])
				GameTooltip:Show()
			end
		end)
		button:SetScript("OnLeave", function(self)
			GameTooltip:Hide()
			setLensActive(frame, win._lens or "rank")
		end)
		lens.buttons[key] = button
		previous = button
	end
	lens.hint = lens:CreateFontString(nil, "OVERLAY")
	lens.hint:SetFont(fontPath(win.db and win.db.title and win.db.title.font or "Cinzel", "Cinzel"), 9, "")
	lens.hint:SetPoint("RIGHT", lens, "RIGHT", -10, 0)
	lens.hint:SetText(L["ALT · PEEK"])
	frame.lens = lens
	setLensActive(frame, win._lens or "rank")
	return lens
end

local function applyLensStyle(win, frame, p)
	local lens = frame.lens
	if not lens then return end
	lens:SetHeight(30)
	lens:SetBackdrop({
		bgFile = "Interface\\Buttons\\WHITE8X8",
		edgeFile = "Interface\\Buttons\\WHITE8X8",
		edgeSize = 1,
	})
	local bg = p.background and p.background.color or { r = 0.01, g = 0.03, b = 0.04, a = 0.8 }
	lens:SetBackdropColor(bg.r, bg.g, bg.b, min(1, (bg.a or 0.8) * 0.72))
	local border = p.title and p.title.bordercolor or { r = 0.3, g = 0.7, b = 0.8, a = 0.3 }
	lens:SetBackdropBorderColor(border.r, border.g, border.b, border.a or 0.3)
	local font = fontPath(p.title and p.title.font or "Cinzel", "Cinzel")
	local buttonWidth = min(82, max(52, ((frame:GetWidth() or 470) - 16) / 4))
	if lens.hint then
		lens.hint:SetFont(font, 9, "")
		lens.hint:SetTextColor((p.columnheadertextcolor or p.title.textcolor).r, (p.columnheadertextcolor or p.title.textcolor).g, (p.columnheadertextcolor or p.title.textcolor).b, 0.55)
		lens.hint:SetShown((frame:GetWidth() or 470) >= 400)
	end
	local previous
	for _, key in ipairs(LENS_ORDER) do
		local button = lens.buttons[key]
		if button then
			button:SetWidth(buttonWidth)
			button:ClearAllPoints()
			if previous then
				button:SetPoint("LEFT", previous, "RIGHT", 0, 0)
			else
				button:SetPoint("LEFT", lens, "LEFT", 8, 0)
			end
			button.text:SetFont(font, 11, "")
			button.text:SetText(L[LENS_LABEL[key]] or LENS_LABEL[key])
			previous = button
		end
	end
	setLensActive(frame, win._lens or "rank")
end

local function createShell(win)
	local frameName = "SkadaBarWindow" .. (win.db.name or "window")
	local frame = _G[frameName]
	if frame then return frame end

	frame = CreateFrame("Frame", frameName, UIParent, "BackdropTemplate")
	frame.win = win
	frame.rows = {}
	frame.rowPool = {}
	frame.rowById = {}
	frame.buttons = {}
	frame.SetButtonsOpacity = function(self, alpha)
		for _, b in ipairs(self.buttons or {}) do b:SetAlpha(alpha) end
	end
	frame.offset = 0
	local hoverTicker = CreateFrame("Frame", nil, frame)
	hoverTicker:SetScript("OnUpdate", function(self, elapsed)
		self._elapsed = (self._elapsed or 0) + elapsed
		if self._elapsed < 0.05 then return end
		self._elapsed = 0
		if frame:IsShown() then
			updateTitleHover(frame)
			updateLensPeek(frame)
		end
	end)
	frame.hoverTicker = hoverTicker
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)
	frame:SetResizable(true)
	if frame.SetResizeBounds then frame:SetResizeBounds(120, 80, 1600, 1200) end
	frame:EnableMouse(true)
	frame:EnableMouseWheel(true)
	frame:SetScript("OnMouseWheel", function(self, direction)
		if self.win then mod:OnMouseWheel(self.win, nil, direction) end
	end)
	frame:SetScript("OnMouseDown", function(self, button)
		local w = self.win
		if not w then return end
		if IsShiftKeyDown() then
			Skada:OpenMenu(w)
		elseif button == "RightButton" then
			w:RightClick()
		end
	end)

	frame.lens = createLensBar(frame, win)

	frame.button = CreateFrame("Button", nil, frame)
	frame.button:SetPoint("BOTTOMLEFT", frame.lens, "TOPLEFT", 0, 0)
	frame.button:SetPoint("BOTTOMRIGHT", frame.lens, "TOPRIGHT", 0, 0)
	frame.button:RegisterForDrag("LeftButton")
	frame.button:SetScript("OnDragStart", function(self)
		local w = self:GetParent().win
		if not w or w.db.barslocked then return end
		self._dragging = true
		self:GetParent():StartMoving()
	end)
	frame.button:SetScript("OnDragStop", function(self)
		local parent = self:GetParent()
		parent:StopMovingOrSizing()
		self._dragging = nil
		savePosition(parent)
	end)
	frame.button:SetScript("OnMouseDown", function(self, button)
		self._startLeft = frame:GetLeft()
		self._startTop = frame:GetTop()
	end)
	frame.button:SetScript("OnMouseUp", function(self, button)
		local w = self:GetParent().win
		if not w then return end
		local moved = math.abs((self._startLeft or frame:GetLeft()) - (frame:GetLeft() or 0)) > 3
			or math.abs((self._startTop or frame:GetTop()) - (frame:GetTop() or 0)) > 3
		if moved or self._dragging then return end
		if button == "LeftButton" then
			Skada:ModeMenu(w)
		elseif button == "RightButton" then
			Skada:SegmentMenu(w)
		end
	end)
	frame.button:SetScript("OnEnter", function(self)
		updateTitleHover(frame)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:ClearLines()
		GameTooltip:AddLine(L["Left click: mode"])
		GameTooltip:AddLine(L["Right click: segment"])
		GameTooltip:Show()
	end)
	frame.button:SetScript("OnLeave", function(self)
		GameTooltip:Hide()
	end)

	frame.displayToggle = Skada:CreateDisplayButton(frame.button, win, 16)
	frame.displayToggle:SetPoint("LEFT", frame.button, "LEFT", 4, 0)

	createActionButton(frame, L["Reset"], "reset", "Interface\\Buttons\\UI-StopButton", function() Skada:ShowPopup() end)
	createActionButton(frame, L["Segment"], "segment", "Interface\\Buttons\\UI-GuildButton-PublicNote-Up", function() Skada:SegmentMenu(frame.win) end)
	createActionButton(frame, L["Mode"], "mode", "Interface\\GROUPFRAME\\UI-GROUP-MAINASSISTICON", function() Skada:ModeMenu(frame.win) end)
	createActionButton(frame, L["Report"], "report", "Interface\\Buttons\\UI-GuildButton-MOTD-Up", function() Skada:ReportMenu(frame.win) end)

	local resizeTicker
	local function finishResize()
		if not frame._resizing then return end
		frame._resizing = false
		frame._resizeStart = nil
		if resizeTicker then resizeTicker:Hide() end
		local step = (frame.rowHeight or 22) + (frame.rowSpacing or 1)
		local spacing = frame.rowSpacing or 1
		local height = frame:GetHeight()
		local width = frame:GetWidth()
		if height and height > 1 then
			local rows = max(1, floor((height + spacing) / step + 0.5))
			frame:SetHeight(rows * step - spacing)
		end
		if frame.win then
			if width and width > 1 then frame.win.db.barwidth = width end
			if frame:GetHeight() > 1 then frame.win.db.background.height = frame:GetHeight() end
			savePosition(frame)
			mod:Layout(frame.win)
			mod:Update(frame.win)
		end
	end

	local resize = CreateFrame("Button", nil, frame)
	resize:SetSize(16, 16)
	resize:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -2, 2)
	resize:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	resize:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
	resize:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	resize:SetAlpha(0.45)
	resize:SetScript("OnEnter", function(self) self:SetAlpha(0.85) end)
	resize:SetScript("OnLeave", function(self) self:SetAlpha(0.45) end)
	resize:SetScript("OnMouseDown", function(_, button)
		if button ~= "LeftButton" then return end
		local x, y = GetCursorPosition()
		local scale = frame:GetEffectiveScale() or 1
		frame._resizeStart = {
			x = x,
			y = y,
			w = frame:GetWidth(),
			h = frame:GetHeight(),
			scale = scale,
		}
		frame._resizing = true
		if resizeTicker then resizeTicker:Show() end
	end)
	resize:SetScript("OnMouseUp", finishResize)
	frame.resizeButton = resize

	resizeTicker = CreateFrame("Frame", nil, frame)
	resizeTicker:Hide()
	resizeTicker:SetScript("OnUpdate", function(self)
		if not frame._resizing then
			self:Hide()
			return
		end
		if not (_G.IsMouseButtonDown and _G.IsMouseButtonDown("LeftButton")) then
			finishResize()
			return
		end
		local start = frame._resizeStart
		if not start then
			finishResize()
			return
		end
		local x, y = GetCursorPosition()
		local scale = start.scale or 1
		if scale <= 0 then scale = 1 end
		local width = max(160, min(1600, start.w + (x - start.x) / scale))
		local height = max(80, min(1200, start.h + (start.y - y) / scale))
		frame:SetSize(width, height)
		if frame.win then
			frame.win.db.barwidth = width
			frame.win.db.background.height = height
			mod:Layout(frame.win)
			mod:Update(frame.win)
		end
	end)
	frame.resizeTicker = resizeTicker

	frame:SetScript("OnSizeChanged", function(self)
		if self._sizingGuard or self._resizing then return end
		self._sizingGuard = true
		local width, height = self:GetWidth(), self:GetHeight()
		if self.win and width and height and width > 1 and height > 1 then
			self.win.db.barwidth = width
			self.win.db.background.height = height
			if self.display == mod then
				mod:Layout(self.win)
				mod:Update(self.win)
			end
		end
		self._sizingGuard = nil
	end)

	frame.header = CreateFrame("Frame", nil, frame.button)
	frame.header.labels = {}
	for i = 1, 3 do
		local fs = frame.header:CreateFontString(nil, "OVERLAY")
		fs:SetJustifyH("RIGHT")
		fs:SetJustifyV("MIDDLE")
		fs:Hide()
		frame.header.labels[i] = fs
	end

	libwindow.RegisterConfig(frame, win.db)
	return frame
end

local function setRowStyle(row, data, win, p, hasIcon)
	local isList = win.metadata and (win.metadata.is_modelist or win.metadata.is_setlist)
	local r, g, b, a = getBarColor(data, win, p)
	if isList then
		-- Lists use full-width bars whose length carries no meaning. Use the
		-- existing alternate-row setting for their bands, with enough opacity
		-- to stay readable over dark and bright backgrounds.
		local alternate = p.alternaterows and row._visibleIndex and row._visibleIndex % 2 == 0
		local shade = alternate and 0.55 or 1.00
		row.fill:Show()
		row.fill:SetVertexColor(r * shade, g * shade, b * shade, 1)
		row.fill:SetAlpha(alternate and 0.70 or 0.30)
	else
		row.fill:Show()
		row.fill:SetAlpha(1)
		row.fill:SetVertexColor(r, g, b, a)
	end

	local class = data.class
	if not issecretvalue(class) and class and p.classcolortext then
		local c = Skada.classcolors[class]
		if c then
			row.label:SetTextColor(c.r, c.g, c.b, c.a or 1)
		else
			row.label:SetTextColor(1, 1, 1, 1)
		end
	else
		local c = p.labelcolor
		row.label:SetTextColor(c.r, c.g, c.b, c.a or 1)
	end
	for i = 1, 3 do
		local fs = row.columns[i]
		if fs then
			if not issecretvalue(class) and class and p.classcolortext then
				local c = Skada.classcolors[class]
				fs:SetTextColor(c and c.r or 1, c and c.g or 1, c and c.b or 1, 1)
			else
				local c = p.valuetextcolor or { r = 1, g = 1, b = 1, a = 1 }
				fs:SetTextColor(c.r, c.g, c.b, c.a or 1)
			end
		end
	end

	local bg = p.barbgcolor
	local bgAlpha = p.transparentbackground and 0 or (bg.a or 0.6)
	local alternate = p.alternaterows and row._visibleIndex and row._visibleIndex % 2 == 0
	if isList then
		local tint = 0.040
		local alpha = p.transparentbackground and 0 or (alternate and 0.26 or 0.10)
		row.bg:SetColorTexture(bg.r + tint, bg.g + tint * 1.15, bg.b + tint * 1.55, alpha)
	elseif p.alternaterows and alternate then
		local d = 0.04
		row.bg:SetColorTexture(max(0, bg.r - d), max(0, bg.g - d), max(0, bg.b - d), min(1, bgAlpha + d))
	else
		row.bg:SetColorTexture(bg.r, bg.g, bg.b, bgAlpha)
	end

	if p.highlightself and row._isSelf then
		local sc = p.selfhighlightcolor or { r = 1, g = 1, b = 1, a = 0.12 }
		row.selfOverlay:SetColorTexture(sc.r, sc.g, sc.b, sc.a or 0.12)
		row.selfOverlay:Show()
	else
		row.selfOverlay:Hide()
	end

	if row.hover then
		local hover = p.hovercolor or { r = 1, g = 1, b = 1, a = 0.075 }
		row.hover:SetColorTexture(hover.r, hover.g, hover.b, hover.a or 0.075)
	end

	if p.showrowseparators then
		local c = p.rowseparatorcolor or { r = 0.3, g = 0.45, b = 0.6, a = 0.25 }
		row.separator:SetColorTexture(c.r, c.g, c.b, c.a or 0.25)
		row.separator:Show()
	else
		row.separator:Hide()
	end

	layoutRowIcon(row, p)
	applyShadow(row.label, p.textshadow)
	for i = 1, 3 do
		applyShadow(row.columns[i], p.textshadow)
	end
end

function mod:Create(window, isNew)
	if window._lens == "ledger" then window._lens = "rank" end
	local frame = createShell(window)
	window.bargroup = frame
	frame.win = window
	frame.display = mod
	frame.offset = frame.offset or 0
	if frame.buttons then
		for _, b in ipairs(frame.buttons) do b:Show() end
	end
	libwindow.RegisterConfig(frame, window.db)
	libwindow.RestorePosition(frame)
	frame:Show()
	mod:Layout(window)
end

function mod:Destroy(win)
	if win.bargroup then
		stopAnimator(win.bargroup)
		if win.bargroup._peek then stopLensPeek(win.bargroup) end
		if win.bargroup.inspector then win.bargroup.inspector:Hide() end
		win.bargroup:Hide()
		win.bargroup.win = nil
		win.bargroup = nil
	end
end

function mod:Wipe(win)
	local frame = win.bargroup
	if not frame then return end
	stopAnimator(frame)
	frame._sparkRow = nil
	frame.offset = 0
	for _, row in ipairs(frame.rows) do
		row:Hide()
		row.id = nil
		row._anim = nil
		row._targetWidth = nil
		row._currentWidth = nil
		row._targetY = nil
		row._currentY = nil
		if row.spark then row.spark:Hide() end
		if row.sparkGlow then row.sparkGlow:Hide() end
		if row.overfill then row.overfill:Hide() end
		if row.hover then row.hover:Hide() end
		frame.rowPool[#frame.rowPool + 1] = row
	end
	frame.rows = {}
	frame.rowById = {}
end

function mod:SetTitle(win, title)
	local frame = win.bargroup
	if not frame or not frame.button then return end
	local secret = issecretvalue(title)
	if not secret and frame._lastTitle == title then return end
	frame._lastTitle = secret and nil or title
	local fs = frame.button:GetFontString()
	if fs then fs:SetText(title) else frame.button:SetText(title) end
end

local function updateColumnHeader(frame, win, spec)
	local header = frame.header
	if not header then return end
	local p = win.db
	local show = p.showcolumnheaders and #spec > 0
	local key = tostring(show) .. ":" .. tostring(#spec)
	for i = 1, #spec do key = key .. "|" .. tostring(spec[i].label) end
	if frame._headerKey == key then return end
	frame._headerKey = key
	frame._headerShown = show
	applyHeaderVisibility(frame)
	for i = 1, 3 do header.labels[i]:Hide() end
	if not show then return end
	local first = 4 - #spec
	local font = fontPath(p.columnheaderfont or p.barfont, "Marcellus")
	local c = p.columnheadertextcolor or p.title.textcolor
	for i = 1, #spec do
		local slot = first + i - 1
		local fs = header.labels[slot]
		fs:SetFont(font, p.columnheaderfontsize or 8, p.columnheaderfontflags or "")
		fs:SetTextColor(c.r, c.g, c.b, (c.a or 1) * 0.8)
		fs:SetText(spec[i].label)
		fs:ClearAllPoints()
		fs:SetPoint("RIGHT", header, "RIGHT", -columnRightOffset(slot), 0)
		fs:Show()
	end
end

local styleInspector

function mod:Layout(win)
	local frame = win.bargroup
	if not frame then return end
	frame._styleVersion = (frame._styleVersion or 0) + 1
	stopAnimator(frame)
	frame._sparkRow = nil
	for _, row in ipairs(frame.rows) do
		row._anim = nil
		row._targetWidth = nil
		row._currentWidth = nil
		row._targetY = nil
		row._currentY = nil
	end
	local p = win.db
	local scale = frame:GetEffectiveScale() or 1
	local barHeight = p.barheight or 22
	local barSpacing = p.barspacing or 1
	local fontSize = p.barfontsize or 13
	if p.compact then
		barHeight = min(barHeight, 16)
		barSpacing = 0
		fontSize = min(fontSize, 12)
	end
	frame.rowHeight = snapPixels(barHeight, scale)
	frame.rowSpacing = snapPixels(barSpacing, scale)
	frame:SetWidth(p.barwidth or 470)
	frame:SetHeight(p.background.height or 300)
	if frame.button then frame.button:SetHeight(p.title.height or 30) end
	local lensVisible = p.showlenses == true
	if frame.button then
		frame.button:ClearAllPoints()
		if lensVisible and frame.lens then
			frame.button:SetPoint("BOTTOMLEFT", frame.lens, "TOPLEFT", 0, 0)
			frame.button:SetPoint("BOTTOMRIGHT", frame.lens, "TOPRIGHT", 0, 0)
		else
			frame.button:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", 0, 0)
			frame.button:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", 0, 0)
		end
	end
	if frame.lens then frame.lens:SetShown(lensVisible) end
	if p.strata then frame:SetFrameStrata(p.strata) end
	frame:SetScale(p.scale or 1)
	frame:SetBackdrop({
		bgFile = mediaBackground(p.background.texture),
		edgeFile = nil,
		tile = p.background.tile and true or false,
		tileSize = p.background.tilesize or 0,
		edgeSize = 0,
	})
	local bg = p.background.color
	frame:SetBackdropColor(bg.r, bg.g, bg.b, bg.a or 1)
	Skada:ApplyBorder(frame, p.background.bordertexture, p.background.bordercolor, p.background.borderthickness)

	local texture = p.bartexturepath or mediaStatusbar(p.bartexture)
	local font = fontPath(p.barfont, "ABF")
	frame._barTexture = texture
	frame._fontPath = font
	frame._fontSize = fontSize
	frame._fontFlags = p.barfontflags or ""
	for _, row in ipairs(frame.rows) do
		row:SetHeight(frame.rowHeight)
		row._barTexture = texture
		row.fill:SetTexture(texture)
		row.overfill:SetTexture(texture)
		row:EnableMouse(not p.clickthrough)
		row:EnableMouseWheel(not p.clickthrough)
		if row.iconFrame then row.iconFrame:EnableMouse(not p.clickthrough) end
		row.fill:SetTexture(texture)
		row.label:SetFont(font, fontSize, p.barfontflags or "")
		for i = 1, 3 do
			local fs = row.columns[i]
			if fs then fs:SetFont(font, fontSize, p.barfontflags or "") end
		end
	end

	local header = frame.header
	if header then
		header:ClearAllPoints()
		header:SetPoint("TOPLEFT", frame.button, "TOPLEFT", 0, 0)
		header:SetPoint("BOTTOMRIGHT", frame.button, "BOTTOMRIGHT", 0, 0)
		header:SetFrameLevel((frame.button:GetFrameLevel() or 1) + 2)
		frame._headerKey = nil
		updateColumnHeader(frame, win, buildColumnSpec(win))
	end
	applyTitleAndActions(win, frame, p)
	applyLensStyle(win, frame, p)
	styleInspector(win, frame, p)
	setButtonsOpacity(frame, (p.hoverbuttons ~= false) and (frame._titleHover and 1 or 0) or 0.25)
	if frame.resizeButton then frame.resizeButton:SetShown(not p.barslocked) end
	frame:EnableMouse(not p.clickthrough)
	if p.enabletitle == false then
		if frame.button then frame.button:Hide() end
		if frame.lens then frame.lens:Hide() end
	else
		if frame.button then frame.button:Show() end
		if frame.lens then frame.lens:SetShown(p.showlenses == true) end
	end
end

local function setIcon(row, data, win, p)
	if p.compact or p.showicons == false then
		if row.icon:IsShown() then row.icon:Hide() end
		if row.iconFrame:IsShown() then row.iconFrame:Hide() end
		row._hasIcon = false
		row.iconSize = 0
		row._iconOffset = 2
		row._specKey = nil
		return false
	end
	local icon, coord
	local role, class, dataIcon = data.role, data.class, data.icon
	if not issecretvalue(dataIcon) and dataIcon == 0 then dataIcon = nil end
	local dataIconSecret = issecretvalue(dataIcon)
	if win.metadata and win.metadata.isspelllist and (dataIconSecret or dataIcon) then
		icon = dataIcon
	elseif not issecretvalue(data.id) and data.id == "total" and p.totalicon then
		icon = p.totalicon
	elseif not issecretvalue(role) and role and role ~= "NONE" and p.roleicons then
		icon = "Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES"
		coord = roleIconCoords[role]
	elseif not issecretvalue(class) and class and p.classicons and classIconCoords[class] then
		icon = "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes"
		coord = classIconCoords[class]
	elseif dataIconSecret or dataIcon then
		icon = dataIcon
	elseif win.metadata and win.metadata.istargetlist then
		icon = "Interface\\Icons\\Ability_Hunter_SniperShot"
	end
	if not issecretvalue(icon) and icon == nil then
		row.icon:Hide()
		row.iconSize = 0
		row._iconOffset = 2
		row._specKey = nil
		row.iconFrame:EnableMouse(false)
		return false
	end
	local ok = pcall(row.icon.SetTexture, row.icon, icon)
	if not ok then
		row.icon:Hide()
		row.iconSize = 0
		row._iconOffset = 2
		row._specKey = nil
		row.iconFrame:EnableMouse(false)
		return false
	end
	if coord then
		row.icon:SetTexCoord(coord[1], coord[2], coord[3], coord[4])
	else
		row.icon:SetTexCoord(0.1, 0.9, 0.1, 0.9)
	end
	row.icon:Show()
	layoutRowIcon(row, p)
	row.iconFrame:EnableMouse(not p.clickthrough)
	row.iconFrame.bar = row
	return true
end

local function iconEnter(iconFrame)
	local row = iconFrame.bar
	local win = row and row.win
	if not row or not win then return end
	if row.spellid then
		Skada:SetTooltipPosition(GameTooltip, win.bargroup)
		GameTooltip:SetHyperlink("spell:" .. row.spellid)
		GameTooltip:Show()
	elseif row.link then
		Skada:SetTooltipPosition(GameTooltip, win.bargroup)
		GameTooltip:SetHyperlink(row.link)
		GameTooltip:Show()
	end
end

local function showMode(win, id, label, mode)
	if win.selectedmode then table.insert(win.history, win.selectedmode) end
	if mode.Enter then pcall(mode.Enter, mode, win, id, label) end
	win:DisplayMode(mode)
end


local pinInspector

local function rowClick(row, button)
	local win = row.win
	if not win then return end
	local data = row.spellData
	if data and not issecretvalue(data.ignore) and data.ignore then return end
	Skada._lastActiveWindow = win
	local click1, click2, click3 = win.metadata.click1, win.metadata.click2, win.metadata.click3
	win._drillSource = row.source
	win._drillIsLocalPlayer = row.isLocalPlayer
	win._drillSourceGUID = row.sourceGUID
	win._drillSourceCreatureID = row.sourceCreatureID
	if button == "RightButton" and IsShiftKeyDown() then
		Skada:OpenMenu(win)
	elseif win.metadata.click then
		win.metadata.click(win, row.id, row.text, button)
	elseif button == "RightButton" then
		win:RightClick()
	elseif button == "LeftButton" and not IsShiftKeyDown() and not IsControlKeyDown()
		and not win.metadata.click and (click1 or click2) then
		pinInspector(win, row)
	elseif click2 and IsShiftKeyDown() then
		showMode(win, row.id, row.text, click2)
	elseif click3 and IsControlKeyDown() then
		showMode(win, row.id, row.text, click3)
	elseif click1 then
		showMode(win, row.id, row.text, click1)
	end
end

local function rowEnter(row)
	if row.hover then row.hover:Show() end
	local win = row.win
	if not win then return end
	win._hoverSource = row.source
	win._hoverIsLocalPlayer = row.isLocalPlayer
	win._hoverSourceGUID = row.sourceGUID
	win._hoverSourceCreatureID = row.sourceCreatureID
	win._hoverSpell = row.spellData
	Skada:SetTooltipPosition(GameTooltip, win.bargroup)
	Skada:ShowTooltip(win, row.id, row.text)
end

local function rowLeave(row)
	if row.hover then row.hover:Hide() end
	local win = row.win
	if not win then return end
	win._hoverSource = nil
	win._hoverIsLocalPlayer = nil
	win._hoverSourceGUID = nil
	win._hoverSourceCreatureID = nil
	win._hoverSpell = nil
	GameTooltip:Hide()
end

local function rowWheel(row, direction)
	local win = row.win
	if not win then return end
	mod:OnMouseWheel(win, nil, direction)
end

local refreshInspector

local function inspectorIcon(texture, data)
	if data and not issecretvalue(data.icon) and data.icon and data.icon ~= 0 then
		if pcall(texture.SetTexture, texture, data.icon) then
			texture:SetTexCoord(0.1, 0.9, 0.1, 0.9)
			return true
		end
	end
	local class = data and data.class
	local coord = type(class) == "string" and not issecretvalue(class) and classIconCoords[class]
	if coord then
		texture:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
		texture:SetTexCoord(coord[1], coord[2], coord[3], coord[4])
		return true
	end
	texture:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
	texture:SetTexCoord(0.1, 0.9, 0.1, 0.9)
	return false
end

local function ensureInspector(frame)
	if frame.inspector then return frame.inspector end
	local f = CreateFrame("Frame", nil, frame, "BackdropTemplate")
	f:SetWidth(292)
	f:SetPoint("TOPLEFT", frame.button, "TOPRIGHT", 8, 0)
	f:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", 8, 0)
	f:SetFrameLevel((frame:GetFrameLevel() or 1) + 6)
	f:EnableMouse(true)
	f:SetBackdrop({
		bgFile = "Interface\\Buttons\\WHITE8X8",
		edgeFile = "Interface\\Buttons\\WHITE8X8",
		edgeSize = 1,
	})
	f.kicker = f:CreateFontString(nil, "OVERLAY")
	f.kicker:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -7)
	f.icon = f:CreateTexture(nil, "ARTWORK")
	f.icon:SetSize(32, 32)
	f.icon:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -21)
	f.name = f:CreateFontString(nil, "OVERLAY")
	f.name:SetPoint("TOPLEFT", f.icon, "TOPRIGHT", 8, 2)
	f.name:SetPoint("RIGHT", f, "RIGHT", -34, 0)
	f.name:SetJustifyH("LEFT")
	f.sub = f:CreateFontString(nil, "OVERLAY")
	f.sub:SetPoint("TOPLEFT", f.name, "BOTTOMLEFT", 0, -4)
	f.sub:SetPoint("RIGHT", f, "RIGHT", -34, 0)
	f.sub:SetJustifyH("LEFT")
	f.close = CreateFrame("Button", nil, f)
	f.close:SetSize(18, 18)
	f.close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -6, -6)
	f.close.text = f.close:CreateFontString(nil, "OVERLAY")
	f.close.text:SetFont(fontPath(frame.win and frame.win.db.barfont, "ABF"), 16, "")
	f.close.text:SetPoint("CENTER", f.close, "CENTER", 0, 0)
	f.close.text:SetText("×")
	f.close:SetScript("OnClick", function()
		local win = f.win
		if win then
			win._inspector = nil
			win._inspectorB = nil
			win._inspectorActive = nil
			win._inspectorTab = nil
			if win.bargroup then
				for _, r in ipairs(win.bargroup.rows or {}) do
					if r.pinMark then r.pinMark:Hide() end
				end
			end
		end
		f:Hide()
	end)
	f.aButton = CreateFrame("Button", nil, f)
	f.aButton:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	f.aButton:SetPoint("TOPRIGHT", f, "TOPRIGHT", -30, 0)
	f.aButton:SetHeight(58)
	f.aActive = f:CreateTexture(nil, "ARTWORK")
	f.aActive:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	f.aActive:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, -58)
	f.aActive:SetWidth(2)
	f.aActive:SetColorTexture(0.55, 0.92, 1.00, 0.85)
	f.aActive:Hide()
	f.aButton:SetScript("OnClick", function()
		local win = f.win
		if win and win._inspector then
			win._inspectorActive = "a"
			refreshInspector(win)
		end
	end)
	f.bStrip = CreateFrame("Button", nil, f)
	f.bStrip:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -60)
	f.bStrip:SetPoint("TOPRIGHT", f, "TOPRIGHT", -28, -60)
	f.bStrip:SetHeight(28)
	f.bStrip.bg = f.bStrip:CreateTexture(nil, "BACKGROUND")
	f.bStrip.bg:SetAllPoints()
	f.bStrip.bg:SetColorTexture(0.35, 0.78, 0.90, 0.07)
	f.bStrip.icon = f.bStrip:CreateTexture(nil, "ARTWORK")
	f.bStrip.icon:SetSize(20, 20)
	f.bStrip.icon:SetPoint("LEFT", f.bStrip, "LEFT", 4, 0)
	f.bStrip.name = f.bStrip:CreateFontString(nil, "OVERLAY")
	f.bStrip.name:SetFont(fontPath(frame.win and frame.win.db.barfont, "ABF"), 11, "")
	f.bStrip.name:SetPoint("LEFT", f.bStrip.icon, "RIGHT", 6, 0)
	f.bStrip.name:SetPoint("RIGHT", f.bStrip, "RIGHT", -48, 0)
	f.bStrip.name:SetJustifyH("LEFT")
	f.bStrip.value = f.bStrip:CreateFontString(nil, "OVERLAY")
	f.bStrip.value:SetFont(fontPath(frame.win and frame.win.db.barfont, "ABF"), 10, "")
	f.bStrip.value:SetPoint("RIGHT", f.bStrip, "RIGHT", -22, 0)
	f.bStrip.value:SetWidth(48)
	f.bStrip.value:SetJustifyH("RIGHT")
	f.bStrip.clear = CreateFrame("Button", nil, f.bStrip)
	f.bStrip.clear:SetSize(18, 18)
	f.bStrip.clear:SetPoint("RIGHT", f.bStrip, "RIGHT", -2, 0)
	f.bStrip.clear.text = f.bStrip.clear:CreateFontString(nil, "OVERLAY")
	f.bStrip.clear.text:SetFont(fontPath(frame.win and frame.win.db.barfont, "ABF"), 13, "")
	f.bStrip.clear.text:SetPoint("CENTER")
	f.bStrip.clear.text:SetText("×")
	f.bStrip.clear:SetScript("OnClick", function()
		local win = f.win
		if win then
			win._inspectorB = nil
			win._inspectorActive = "a"
			refreshInspector(win)
		end
	end)
	f.bStrip:SetScript("OnClick", function()
		local win = f.win
		if win and win._inspector then
			win._inspectorActive = "b"
			refreshInspector(win)
		end
	end)
	f.tabs = CreateFrame("Frame", nil, f)
	f.tabs:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -92)
	f.tabs:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -92)
	f.tabs:SetHeight(28)
	f.tabButtons = {}
	for _, key in ipairs({ "spells", "targets" }) do
		local b = CreateFrame("Button", nil, f.tabs)
		b:SetHeight(28)
		b:SetWidth(112)
		if key == "spells" then
			b:SetPoint("LEFT", f.tabs, "LEFT", 0, 0)
		else
			b:SetPoint("LEFT", f.tabs, "LEFT", 112, 0)
		end
		b.text = b:CreateFontString(nil, "OVERLAY")
		b.text:SetFont(fontPath(frame.win and frame.win.db.columnheaderfont or "Marcellus", "Marcellus"), 10, "")
		b.text:SetPoint("CENTER", b, "CENTER", 0, 0)
		b.text:SetText(key == "spells" and L["Spells"] or L["Targets"])
		b.bg = b:CreateTexture(nil, "BACKGROUND")
		b.bg:SetAllPoints()
		b.bg:SetColorTexture(0.35, 0.78, 0.90, 0.12)
		b.bg:Hide()
		b.line = b:CreateTexture(nil, "ARTWORK")
		b.line:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 6, 0)
		b.line:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -6, 0)
		b.line:SetHeight(2)
		b.line:SetColorTexture(0.55, 0.92, 1.00, 0.85)
		b.line:Hide()
		b.key = key
		b:SetScript("OnClick", function()
			local win = f.win
			if win and win._inspector then
				win._inspectorTab = key
				refreshInspector(win)
			end
		end)
		f.tabButtons[key] = b
	end
	f.body = CreateFrame("Frame", nil, f)
	f.body:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -122)
	f.body:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	f.rows = {}
	for i = 1, 12 do
		local row = CreateFrame("Frame", nil, f.body)
		row:SetHeight(42)
		row:SetPoint("TOPLEFT", f.body, "TOPLEFT", 10, -(i - 1) * 44)
		row:SetPoint("TOPRIGHT", f.body, "TOPRIGHT", -10, -(i - 1) * 44)
		row.fill = row:CreateTexture(nil, "ARTWORK")
		row.fill:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -4)
		row.fill:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 4)
		row.fill:SetTexture("Interface\\Buttons\\WHITE8X8")
		row.fillB = row:CreateTexture(nil, "OVERLAY")
		row.fillB:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 1)
		row.fillB:SetHeight(3)
		row.fillB:SetTexture("Interface\\Buttons\\WHITE8X8")
		row.fillB:Hide()
		row.icon = row:CreateTexture(nil, "OVERLAY")
		row.icon:SetSize(24, 24)
		row.icon:SetPoint("LEFT", row, "LEFT", 6, 0)
		row.name = row:CreateFontString(nil, "OVERLAY")
		row.name:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
		row.name:SetPoint("RIGHT", row, "RIGHT", -64, 0)
		row.name:SetJustifyH("LEFT")
		row.value = row:CreateFontString(nil, "OVERLAY")
		row.value:SetPoint("RIGHT", row, "RIGHT", -42, 0)
		row.value:SetWidth(58)
		row.value:SetJustifyH("RIGHT")
		row.pct = row:CreateFontString(nil, "OVERLAY")
		row.pct:SetPoint("RIGHT", row, "RIGHT", 0, 0)
		row.pct:SetWidth(38)
		row.pct:SetJustifyH("RIGHT")
		row.bValue = row:CreateFontString(nil, "OVERLAY")
		row.bValue:SetPoint("RIGHT", row, "RIGHT", -54, 0)
		row.bValue:SetWidth(50)
		row.bValue:SetJustifyH("RIGHT")
		row.bValue:Hide()
		row.delta = row:CreateFontString(nil, "OVERLAY")
		row.delta:SetPoint("RIGHT", row, "RIGHT", 0, 0)
		row.delta:SetWidth(48)
		row.delta:SetJustifyH("RIGHT")
		row.delta:Hide()
		row:SetScript("OnEnter", function(self)
			if self.data then
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:ClearLines()
				GameTooltip:AddLine(self.data.label or "")
				GameTooltip:Show()
			end
		end)
		row:SetScript("OnLeave", function() GameTooltip:Hide() end)
		f.rows[i] = row
	end
	f.empty = f:CreateFontString(nil, "OVERLAY")
	f.empty:SetFont(fontPath(frame.win and frame.win.db.barfont, "ABF"), 11, "")
	f.empty:SetPoint("CENTER", f.body, "CENTER", 0, 0)
	f.empty:SetText(L["No details available"])
	f.footer = f:CreateFontString(nil, "OVERLAY")
	f.footer:SetFont(fontPath(frame.win and frame.win.db.barfont, "ABF"), 9, "")
	f.footer:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 12, 8)
	f.footer:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 8)
	f.footer:SetJustifyH("LEFT")
	f.footer:SetText(L["Pinned · Shift-click a row for the full view"])
	f:Hide()
	f.win = frame.win
	frame.inspector = f
	return f
end

styleInspector = function(win, frame, p)
	local f = frame.inspector
	if not f then return end
	f.win = win
	local bg = p.background and p.background.color or { r = 0.01, g = 0.03, b = 0.04, a = 0.9 }
	f:SetBackdrop({
		bgFile = mediaBackground(p.background and p.background.texture),
		edgeFile = nil,
		tile = p.background and p.background.tile and true or false,
		tileSize = p.background and p.background.tilesize or 0,
		edgeSize = 0,
	})
	f:SetBackdropColor(bg.r, bg.g, bg.b, max(0.75, bg.a or 0.9))
	Skada:ApplyBorder(f, p.background and p.background.bordertexture, p.background and p.background.bordercolor, p.background and p.background.borderthickness)
	local accent = p.valuetextcolor or p.title.textcolor or p.labelcolor or { r = 0.55, g = 0.92, b = 1.00 }
	local accentAlpha = accent.a or 1
	local headerColor = p.columnheadertextcolor or p.title.textcolor
	f.kicker:SetFont(fontPath(p.columnheaderfont or "Marcellus", "Marcellus"), 9, "")
	f.kicker:SetTextColor(headerColor.r, headerColor.g, headerColor.b, 0.8)
	f.name:SetFont(fontPath(p.title.font, "Cinzel"), max(16, (p.title.fontsize or 13) + 2), "")
	f.name:SetTextColor((p.title.textcolor or p.labelcolor).r, (p.title.textcolor or p.labelcolor).g, (p.title.textcolor or p.labelcolor).b, 1)
	f.sub:SetFont(fontPath(p.barfont, "ABF"), 11, "")
	f.sub:SetTextColor((p.valuetextcolor or p.labelcolor).r, (p.valuetextcolor or p.labelcolor).g, (p.valuetextcolor or p.labelcolor).b, 0.9)
	f.close.text:SetFont(fontPath(p.barfont, "ABF"), 16, "")
	f.close.text:SetTextColor((p.title.textcolor or p.labelcolor).r, (p.title.textcolor or p.labelcolor).g, (p.title.textcolor or p.labelcolor).b, 0.8)
	f.aActive:SetColorTexture(accent.r, accent.g, accent.b, 0.85)
	local stripIcon = min(24, (p.barheight or 22) + 2)
	f.bStrip.icon:SetSize(stripIcon, stripIcon)
	f.bStrip.name:SetFont(fontPath(p.barfont, "ABF"), 11, "")
	f.bStrip.name:SetTextColor((p.labelcolor or p.title.textcolor).r, (p.labelcolor or p.title.textcolor).g, (p.labelcolor or p.title.textcolor).b, 1)
	f.bStrip.value:SetFont(fontPath(p.barfont, "ABF"), 10, "")
	f.bStrip.value:SetTextColor((p.valuetextcolor or p.labelcolor).r, (p.valuetextcolor or p.labelcolor).g, (p.valuetextcolor or p.labelcolor).b, 0.9)
	f.bStrip.clear.text:SetFont(fontPath(p.barfont, "ABF"), 13, "")
	f.bStrip.clear.text:SetTextColor((p.title.textcolor or p.labelcolor).r, (p.title.textcolor or p.labelcolor).g, (p.title.textcolor or p.labelcolor).b, 0.7)
	for _, key in ipairs({ "spells", "targets" }) do
		local b = f.tabButtons[key]
		b.text:SetFont(fontPath(p.columnheaderfont or p.barfont, "Marcellus"), max(9, min(12, (p.columnheaderfontsize or 8) + 1)), "")
		if b.bg then b.bg:SetColorTexture(accent.r, accent.g, accent.b, 0.14) end
		if b.line then b.line:SetColorTexture(accent.r, accent.g, accent.b, 0.85) end
	end
	local rowHeight = max(34, min(48, (p.barheight or 22) + 18))
	local rowStep = rowHeight + 4
	f.rowHeight = rowHeight
	f.rowStep = rowStep
	local pad = 3 + (p.iconpadding or 0)
	local iconSize = min(rowHeight - 8, (p.barheight or 22) + 2)
	for i, row in ipairs(f.rows) do
		row:SetHeight(rowHeight)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", f.body, "TOPLEFT", 10, -(i - 1) * rowStep)
		row:SetPoint("TOPRIGHT", f.body, "TOPRIGHT", -10, -(i - 1) * rowStep)
		row.icon:SetSize(iconSize, iconSize)
		row.icon:ClearAllPoints()
		row.icon:SetPoint("LEFT", row, "LEFT", pad, 0)
		row.name:SetFont(fontPath(p.barfont, "ABF"), min(13, p.barfontsize or 13), p.barfontflags or "")
		row.value:SetFont(fontPath(p.barfont, "ABF"), min(12, p.barfontsize or 13), p.barfontflags or "")
		row.pct:SetFont(fontPath(p.barfont, "ABF"), min(11, p.barfontsize or 13), p.barfontflags or "")
		row.bValue:SetFont(fontPath(p.barfont, "ABF"), min(11, p.barfontsize or 13), p.barfontflags or "")
		row.delta:SetFont(fontPath(p.barfont, "ABF"), min(11, p.barfontsize or 13), p.barfontflags or "")
		row.name:SetTextColor((p.labelcolor or p.title.textcolor).r, (p.labelcolor or p.title.textcolor).g, (p.labelcolor or p.title.textcolor).b, 1)
		row.value:SetTextColor((p.valuetextcolor or p.labelcolor).r, (p.valuetextcolor or p.labelcolor).g, (p.valuetextcolor or p.labelcolor).b, 1)
		row.pct:SetTextColor(headerColor.r, headerColor.g, headerColor.b, 0.9)
		row.bValue:SetTextColor((p.valuetextcolor or p.labelcolor).r, (p.valuetextcolor or p.labelcolor).g, (p.valuetextcolor or p.labelcolor).b, 0.9)
		row.delta:SetTextColor(headerColor.r, headerColor.g, headerColor.b, 0.9)
	end
	f.empty:SetFont(fontPath(p.barfont, "ABF"), 11, "")
	f.empty:SetTextColor(headerColor.r, headerColor.g, headerColor.b, 0.6)
	f.footer:SetFont(fontPath(p.barfont, "ABF"), 9, "")
	f.footer:SetTextColor(headerColor.r, headerColor.g, headerColor.b, 0.55)
	f._accent = accent
end

local function buildInspectorRows(win, state, tab)
	local mode = (tab == "targets") and win.metadata.click2 or win.metadata.click1
	if not mode or not mode.Update then return {} end
	local set = win:get_selected_set()
	if type(set) ~= "table" then return {} end
	local proxy = setmetatable({
		dataset = {},
		metadata = {},
		db = win.db,
		changed = false,
		Wipe = function() end,
		_drillSource = state.source,
		_drillIsLocalPlayer = state.isLocalPlayer,
		_drillSourceGUID = state.sourceGUID,
		_drillSourceCreatureID = state.sourceCreatureID,
	}, { __index = win })
	local oldPlayer, oldTitle = mode.playerid, mode.title
	local ok = pcall(function()
		if mode.Enter then mode.Enter(win, state.id, state.label) end
		mode:Update(proxy, set)
	end)
	mode.playerid, mode.title = oldPlayer, oldTitle
	if not ok then return {} end
	local rows = {}
	for _, data in ipairs(proxy.dataset or {}) do
		if type(data) == "table" and data.id and not data.ignore then
			rows[#rows + 1] = data
		end
	end
	return rows
end

local function inspectorSub(state)
	local sub = ""
	if state and state.valueText1 ~= nil then
		local ok, text = pcall(string.format, "%s", state.valueText1)
		if ok then sub = text end
	end
	if state and state.valueText2 ~= nil then
		local ok, text = pcall(string.format, "%s · %s DPS", sub, state.valueText2)
		if ok then sub = text end
	end
	return sub
end

local function inspectorKey(data, index)
	local spellid = data.spellid
	if type(spellid) == "number" and not issecretvalue(spellid) and spellid > 0 then
		return "spell:" .. spellid
	end
	local label = data.label
	if type(label) == "string" and not issecretvalue(label) then
		return "name:" .. label
	end
	local id = data.id
	if (type(id) == "number" or type(id) == "string") and not issecretvalue(id) then
		return "id:" .. tostring(id)
	end
	return "order:" .. index
end

local function mergeInspectorRows(aRows, bRows)
	local entries, byKey = {}, {}
	for i, data in ipairs(aRows) do
		local key = inspectorKey(data, i)
		local entry = byKey[key]
		if not entry then
			entry = { a = data, label = data.label, order = #entries + 1 }
			byKey[key] = entry
			entries[#entries + 1] = entry
		end
	end
	for i, data in ipairs(bRows) do
		local key = inspectorKey(data, i)
		local entry = byKey[key]
		if entry then
			entry.b = data
		else
			entry = { b = data, label = data.label, order = #entries + 1 }
			byKey[key] = entry
			entries[#entries + 1] = entry
		end
	end
	table.sort(entries, function(x, y)
		local xv = (x.a and x.a.value) or 0
		local yv = (y.a and y.a.value) or 0
		local xb = (x.b and x.b.value) or 0
		local yb = (y.b and y.b.value) or 0
		if type(xb) ~= "number" or issecretvalue(xb) then xb = 0 end
		if type(yb) ~= "number" or issecretvalue(yb) then yb = 0 end
		if type(xv) == "number" and not issecretvalue(xv)
			and type(yv) == "number" and not issecretvalue(yv) then
			xv = max(xv, xb)
			yv = max(yv, yb)
			if xv == yv then return x.order < y.order end
			return xv > yv
		end
		return x.order < y.order
	end)
	return entries
end

local function inspectorDelta(a, b)
	local av, bv = a and a.value, b and b.value
	if type(av) == "number" and type(bv) == "number"
		and not issecretvalue(av) and not issecretvalue(bv) then
		local delta = av - bv
		if math.abs(delta) < 0.5 then return "0" end
		return (delta > 0 and "+" or "-") .. Skada:FormatNumber(math.abs(delta))
	end
	return ""
end

local function layoutInspectorRow(row, compare)
	row.name:ClearAllPoints()
	row.value:ClearAllPoints()
	row.bValue:ClearAllPoints()
	row.delta:ClearAllPoints()
	row.pct:ClearAllPoints()
	if compare then
		row.name:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
		row.name:SetPoint("RIGHT", row, "RIGHT", -170, 0)
		row.value:SetPoint("RIGHT", row, "RIGHT", -112, 0)
		row.value:SetWidth(52)
		row.bValue:SetPoint("RIGHT", row, "RIGHT", -58, 0)
		row.bValue:SetWidth(52)
		row.delta:SetPoint("RIGHT", row, "RIGHT", 0, 0)
		row.delta:SetWidth(50)
		row.pct:Hide()
		row.bValue:Show()
		row.delta:Show()
	else
		row.name:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
		row.name:SetPoint("RIGHT", row, "RIGHT", -64, 0)
		row.value:SetPoint("RIGHT", row, "RIGHT", -42, 0)
		row.value:SetWidth(58)
		row.pct:SetPoint("RIGHT", row, "RIGHT", 0, 0)
		row.pct:SetWidth(38)
		row.pct:Show()
		row.bValue:Hide()
		row.delta:Hide()
	end
end

local function refreshInspectorState(win, state)
	if not state or issecretvalue(state.id) then return end
	for _, data in ipairs(win.dataset or {}) do
		if data.id == state.id then
			state.source = data.source or state.source
			state.sourceGUID = data.sourceGUID or state.sourceGUID
			state.sourceCreatureID = data.sourceCreatureID or state.sourceCreatureID
			state.isLocalPlayer = data.isLocalPlayer
			state.class = data.class or state.class
			state.valueText1 = data.valueText1
			state.valueText2 = data.valueText2
			return
		end
	end
end

local function updateInspectorMarks(win)
	local a, b = win._inspector, win._inspectorB
	for _, row in ipairs(win.bargroup and win.bargroup.rows or {}) do
		if row.pinMark then
			local isA = a and not issecretvalue(a.id) and not issecretvalue(row.id) and row.id == a.id
			local isB = b and not issecretvalue(b.id) and not issecretvalue(row.id) and row.id == b.id
			row.pinMark:SetShown((isA or isB) and true or false)
			if isA then
				row.pinMark:SetColorTexture(0.55, 0.92, 1.00, 0.9)
			elseif isB then
				row.pinMark:SetColorTexture(1.00, 0.72, 0.30, 0.9)
			end
		end
	end
end

refreshInspector = function(win)
	local frame = win and win.bargroup
	local a = win and win._inspector
	local b = win and win._inspectorB
	if not frame or not a then
		if frame and frame.inspector then frame.inspector:Hide() end
		return
	end
	if not frame:IsShown() or not (win.metadata and (win.metadata.click1 or win.metadata.click2)) then
		if frame.inspector then frame.inspector:Hide() end
		return
	end
	local f = ensureInspector(frame)
	f.win = win
	local active = win._inspectorActive
	if active ~= "a" and active ~= "b" then
		active = b and "b" or "a"
		win._inspectorActive = active
	end
	local tab = win._inspectorTab or a.tab
	if tab == "targets" and not win.metadata.click2 then tab = "spells" end
	if tab == "spells" and not win.metadata.click1 then tab = "targets" end
	if not tab then tab = win.metadata.click1 and "spells" or "targets" end
	win._inspectorTab = tab
	refreshInspectorState(win, a)
	refreshInspectorState(win, b)
	local compare = b ~= nil
	local baseWidth = max(296, min(340, floor((win.db.barwidth or 470) * 0.64)))
	f:SetWidth(compare and (baseWidth + 74) or baseWidth)
	styleInspector(win, frame, win.db)
	local accent = f._accent or win.db.valuetextcolor or win.db.title.textcolor or { r = 0.55, g = 0.92, b = 1.00 }
	-- Primary player header
	inspectorIcon(f.icon, a)
	local aName = a.label or ""
	if compare and type(aName) == "string" and not issecretvalue(aName) then
		local ok, text = pcall(string.format, "A · %s", aName)
		if ok then aName = text end
	end
	f.name:SetText(aName)
	f.sub:SetText(inspectorSub(a))
	f.aActive:SetShown(active == "a")
	f.kicker:SetText(compare and L["PINNED PLAYERS"] or L["PINNED PLAYER"])
	-- Second slot
	local strip = f.bStrip
	strip:Show()
	if b then
		inspectorIcon(strip.icon, b)
		local ok, text = pcall(string.format, "B · %s", b.label or "")
		strip.name:SetText(ok and text or "B")
		strip.value:SetText(b.valueText1 or "")
		strip.clear:Show()
		strip.bg:SetColorTexture(accent.r, accent.g, accent.b, active == "b" and 0.16 or 0.06)
	else
		inspectorIcon(strip.icon, {})
		strip.name:SetText(L["+ Compare"])
		strip.value:SetText("")
		strip.clear:Hide()
		strip.bg:SetColorTexture(accent.r, accent.g, accent.b, active == "b" and 0.16 or 0.04)
	end
	for _, key in ipairs({ "spells", "targets" }) do
		local tabButton = f.tabButtons[key]
		local available = (key == "spells" and win.metadata.click1) or (key == "targets" and win.metadata.click2)
		tabButton:SetShown(available and true or false)
		tabButton._active = key == tab
		tabButton.text:SetTextColor(tabButton._active and 0.92 or 0.51, tabButton._active and 1.00 or 0.67, tabButton._active and 1.00 or 0.73, tabButton._active and 1 or 0.8)
		if tabButton.bg then tabButton.bg:SetShown(tabButton._active) end
		tabButton.line:SetShown(tabButton._active)
	end
	local aRows = buildInspectorRows(win, a, tab)
	local entries
	if compare then
		entries = mergeInspectorRows(aRows, buildInspectorRows(win, b, tab))
	else
		entries = {}
		for i, data in ipairs(aRows) do
			entries[#entries + 1] = { a = data, label = data.label, order = i }
		end
	end
	local maxvalue = 1
	for _, entry in ipairs(entries) do
		for _, data in ipairs({ entry.a, entry.b }) do
			if data and type(data.value) == "number" and not issecretvalue(data.value) then
				maxvalue = max(maxvalue, data.value)
			end
		end
	end
	local inspectorHeight = (frame:GetHeight() or 240) + (frame.button:GetHeight() or 30)
		+ ((win.db.showlenses == true) and 30 or 0)
	local maxRows = max(1, floor((inspectorHeight - 122 - 10) / (f.rowStep or 44)))
	local p = win.db
	for i, row in ipairs(f.rows) do
		local entry = entries[i]
		local data = entry and (entry.a or entry.b)
		if entry and data and i <= maxRows then
			layoutInspectorRow(row, compare)
			row.data = data
			inspectorIcon(row.icon, data)
			row.name:SetText(entry.label or data.label or "")
			if compare then
				row.value:SetText(entry.a and (entry.a.valueText1 or entry.a.valuetext) or "—")
				row.bValue:SetText(entry.b and (entry.b.valueText1 or entry.b.valuetext) or "—")
				local delta = inspectorDelta(entry.a, entry.b)
				row.delta:SetText(delta)
				if delta ~= "" and not issecretvalue(delta) then
					if string.sub(delta, 1, 1) == "+" then
						row.delta:SetTextColor(0.52, 0.88, 0.58)
					elseif string.sub(delta, 1, 1) == "-" then
						row.delta:SetTextColor(0.95, 0.48, 0.42)
					else
						row.delta:SetTextColor(0.75, 0.82, 0.88)
					end
				end
				local rA, gA, bA = 0.55, 0.78, 0.92
				if entry.a then rA, gA, bA = getBarColor(entry.a, win, p) end
				row.fill:SetColorTexture(rA, gA, bA, 0.28)
				row.fillB:SetColorTexture(accent.r, accent.g, accent.b, 0.42)
				local rowWidth = row:GetWidth() or 300
				local av = entry.a and entry.a.value
				local bv = entry.b and entry.b.value
				if type(av) == "number" and not issecretvalue(av) then
					row.fill:SetWidth(max(4, rowWidth * min(1, av / maxvalue)))
				else
					row.fill:SetWidth(max(4, rowWidth * 0.25))
				end
				if type(bv) == "number" and not issecretvalue(bv) then
					row.fillB:SetWidth(max(4, rowWidth * min(1, bv / maxvalue)))
				else
					row.fillB:SetWidth(max(4, rowWidth * 0.15))
				end
				row.fillB:Show()
				row.pct:Hide()
			else
				row.value:SetText(data.valueText1 or data.valuetext or "")
				row.pct:SetText(data.valueText3 or "")
				row.fillB:Hide()
				local value = data.value
				local ratio = 0
				if type(value) == "number" and not issecretvalue(value) then
					ratio = min(1, value / max(1, maxvalue))
				else
					ratio = max(0.08, 1 - (i - 1) * 0.07)
				end
				row.fill:SetWidth(max(4, (row:GetWidth() or 200) * ratio))
				local r, g, b2, aa = getBarColor(data, win, p)
				row.fill:SetColorTexture(r, g, b2, 0.32)
			end
			row:Show()
		else
			row.data = nil
			row.fillB:Hide()
			row:Hide()
		end
	end
	f.empty:SetShown(#entries == 0)
	f.empty:SetText(L["No details available"])
	if compare then
		f.footer:SetText(L["A/B: click a header to choose a slot · Shift-click for full view"])
	else
		f.footer:SetText(L["Click another row to compare · Shift-click for full view"])
	end
	updateInspectorMarks(win)
	f:Show()
end

pinInspector = function(win, row)
	if not win or not row then return end
	local data = row.spellData
	local state = {
		id = row.id,
		label = row.text or (data and data.label),
		source = row.source,
		sourceGUID = row.sourceGUID,
		sourceCreatureID = row.sourceCreatureID,
		isLocalPlayer = row.isLocalPlayer,
		class = data and data.class,
		valueText1 = data and data.valueText1,
		valueText2 = data and data.valueText2,
		tab = win.metadata.click1 and "spells" or "targets",
	}
	local a, b = win._inspector, win._inspectorB
	if not a then
		win._inspector = state
		win._inspectorB = nil
		win._inspectorActive = "a"
	elseif not b then
		if not issecretvalue(a.id) and not issecretvalue(state.id) and a.id == state.id then
			win._inspectorActive = "a"
		else
			win._inspectorB = state
			win._inspectorActive = "b"
		end
	elseif not issecretvalue(a.id) and not issecretvalue(state.id) and a.id == state.id then
		win._inspectorActive = "a"
	elseif not issecretvalue(b.id) and not issecretvalue(state.id) and b.id == state.id then
		win._inspectorActive = "b"
	elseif win._inspectorActive == "a" then
		win._inspector = state
	else
		win._inspectorB = state
	end
	if not win._inspectorTab then win._inspectorTab = state.tab end
	refreshInspector(win)
end

local function resetRowForUse(row)
	row.label._skadaText = nil
	row.label:SetText("")
	for i = 1, 3 do
		local fs = row.columns[i]
		if fs then
			fs._skadaText = nil
			fs:SetText("")
			fs:Hide()
		end
	end
	row._specKey = nil
	row._singleText = nil
	row._iconKey = nil
	row._styleKey = nil
	row._hasIcon = false
	row.iconSize = 0
	row._iconOffset = 2
	row._barTexture = nil
	row._anim = nil
	row._targetWidth = nil
	row._currentWidth = nil
	row._targetY = nil
	row._currentY = nil
	if row.overfill then row.overfill:Hide() end
	if row.hover then row.hover:Hide() end
	if row.pinMark then row.pinMark:Hide() end
end

local function acquireRow(frame)
	local row = table.remove(frame.rowPool)
	if not row then
		row = createRow(frame)
		row.win = frame.win
		row:SetScript("OnEnter", rowEnter)
		row:SetScript("OnLeave", rowLeave)
		row:SetScript("OnMouseDown", rowClick)
		row:SetScript("OnMouseWheel", rowWheel)
		row:EnableMouseWheel(true)
		row.iconFrame:SetScript("OnEnter", iconEnter)
		row.iconFrame:SetScript("OnLeave", function() GameTooltip:Hide() end)
		row.iconFrame:SetScript("OnMouseDown", function(iconFrame, button)
			if button == "LeftButton" and not IsShiftKeyDown() then
				rowClick(iconFrame.bar, button)
			end
		end)
	end
	row.win = frame.win
	resetRowForUse(row)
	row:Show()
	return row
end

local function releaseRow(frame, row)
	local id = row.id
	row:Hide()
	row.id = nil
	row._anim = nil
	row._targetWidth = nil
	row._currentWidth = nil
	row._currentY = nil
	row._targetY = nil
	if row.spark then row.spark:Hide() end
	if row.sparkGlow then row.sparkGlow:Hide() end
	if row.overfill then row.overfill:Hide() end
	if row.hover then row.hover:Hide() end
	if row.pinMark then row.pinMark:Hide() end
	if id ~= nil then frame.rowById[id] = nil end
	frame.rowPool[#frame.rowPool + 1] = row
end

local function anchorRow(row, frame, y, growup)
	row:ClearAllPoints()
	if growup then
		row:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, y)
		row:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, y)
	else
		row:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -y)
		row:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -y)
	end
end

local function stepAnimations(frame, elapsed)
	local active = false
	local dt = min(elapsed or 0, 0.10)
	local decay = math.exp(-dt / SMOOTH_TAU)
	for _, row in ipairs(frame.rows) do
		local target = row._targetWidth
		if target then
			local current = row._currentWidth or target
			local diff = target - current
			if math.abs(diff) <= 0.5 then
				row._currentWidth = target
				row._targetWidth = nil
				row.fill:SetWidth(target)
			else
				current = target + (current - target) * decay
				row._currentWidth = current
				row.fill:SetWidth(current)
				active = true
			end
		end
		local anim = row._anim
		if anim then
			anim.elapsed = (anim.elapsed or 0) + dt
			local t = min(1, anim.elapsed / 0.16)
			local eased = t * t * (3 - 2 * t)
			local y = anim.fromY + (anim.toY - anim.fromY) * eased
			row._currentY = y
			anchorRow(row, frame, y, row._growup)
			if t >= 1 then
				row._currentY = anim.toY
				row._anim = nil
			else
				active = true
			end
		end
	end
	local sparkRow = frame._sparkRow
	local spark = sparkRow and sparkRow.spark
	if spark and frame.win and frame.win.db.spark then
		local phase = (GetTime() % SPARK_PERIOD) / SPARK_PERIOD
		local wave = math.sin(phase * 6.283185307)
		local pulse = 0.92 + 0.08 * wave
		local height = frame.rowHeight or 22
		spark:SetAlpha(pulse)
		spark:SetWidth(height * 1.35 * pulse)
		local glow = sparkRow.sparkGlow
		if glow then
			glow:SetAlpha(0.30 + 0.10 * wave)
			glow:SetWidth(height * 2.7 * pulse)
		end
		active = true
	end
	if not active then
		frame:SetScript("OnUpdate", nil)
		frame._animating = false
	end
end

local function ensureAnimator(frame)
	if frame._animating then return end
	frame._animating = true
	frame:SetScript("OnUpdate", stepAnimations)
end

stopAnimator = function(frame)
	frame:SetScript("OnUpdate", nil)
	frame._animating = false
	frame._sparkRow = nil
	for _, row in ipairs(frame.rows or {}) do
		row._anim = nil
		row._targetY = nil
		row._currentY = nil
	end
end

function mod:Update(win)
	local frame = win.bargroup
	if not frame then return end
	local p = win.db
	local dataset = getRenderDataset(win, true)
	local spec = buildColumnSpec(win)
	local singleSpec = (Skada.db.profile.disablecolumns and buildColumnSpec(win, true)) or nil
	updateColumnHeader(frame, win, spec)
	local maxvalue = win.metadata.maxvalue or 1
	if type(maxvalue) ~= "number" or maxvalue <= 0 then maxvalue = 1 end
	local step = (frame.rowHeight or 22) + (frame.rowSpacing or 1)
	local visibleRows = visibleRowCount(frame)
	local sticky, scroll = splitStickyRows(win, dataset)
	local scrollVisible = max(0, visibleRows - #sticky)
	local maxOffset = max(0, #scroll - scrollVisible)
	if (frame.offset or 0) > maxOffset then frame.offset = maxOffset end
	local startIndex = min((frame.offset or 0) + 1, max(#scroll, 1))
	local endIndex = min(#scroll, startIndex + scrollVisible - 1)
	local render = {}
	for i = 1, #sticky do render[#render + 1] = sticky[i] end
	for i = startIndex, endIndex do render[#render + 1] = scroll[i] end
	local specKey = table.concat({ tostring(frame:GetWidth()), tostring(#spec), tostring(p.iconscale), tostring(p.classicons), tostring(p.roleicons) }, ":")
	local fillVersion = tostring(p.barorientation or 1) .. ":" .. tostring(p.barinset or 0)
	local styleVersion = frame._styleVersion or 0
	local viewTitle = win.metadata and win.metadata.title
	if not issecretvalue(viewTitle) and frame._lastViewTitle ~= viewTitle then
		frame._lastViewTitle = viewTitle
		frame._skipAnimation = true
	end
	if frame._lastSelectedMode ~= win.selectedmode then
		frame._lastSelectedMode = win.selectedmode
		frame._skipAnimation = true
	end

	frame._sparkRow = nil
	local sparkPlaced = false
	local kept = {}
	local nr = 1
	local visibleIndex = 0
	for i = 1, #render do
		local data = render[i]
		if data.id then
			local row = frame.rowById[data.id]
			if not row then
				row = acquireRow(frame)
				row.id = data.id
				frame.rowById[data.id] = row
				frame.rows[#frame.rows + 1] = row
			end
			kept[row] = true
			row.win = win
			row.text = data.label
			row.spellData = data
			row.spellid = data.spellid
			row.link = data.hyperlink
			row.source = data.source or win._drillSource
			row.isLocalPlayer = data.isLocalPlayer
			row.sourceGUID = data.sourceGUID or win._drillSourceGUID
			row.sourceCreatureID = data.sourceCreatureID or win._drillSourceCreatureID
			local pinned = win._inspector and not issecretvalue(win._inspector.id)
				and not issecretvalue(data.id) and data.id == win._inspector.id
			if row.pinMark then row.pinMark:SetShown(pinned and true or false) end
			visibleIndex = visibleIndex + 1
			row._visibleIndex = visibleIndex
			if row:GetHeight() ~= frame.rowHeight then row:SetHeight(frame.rowHeight) end
			if row._barTexture ~= frame._barTexture then
				row._barTexture = frame._barTexture
				row.fill:SetTexture(frame._barTexture or "Interface\\Buttons\\WHITE8X8")
			end

			local iconKey = secretKey(data.role) .. "|" .. secretKey(data.class) .. "|" .. secretKey(data.icon) .. "|" .. tostring(p.roleicons) .. "|" .. tostring(p.classicons) .. "|" .. tostring(p.compact) .. "|" .. tostring(p.showicons)
			if row._iconKey ~= iconKey or issecretvalue(data.icon) then
				row._iconKey = iconKey
				row._hasIcon = setIcon(row, data, win, p)
			end

			if row._specKey ~= specKey then
				row._specKey = specKey
				layoutRowText(row, frame, spec, p, row._hasIcon)
			end

			local isSelf = data.isSelf == true
			local playerGUID = UnitGUID("player")
			if not isSelf and not issecretvalue(data.id) and type(playerGUID) == "string"
				and not issecretvalue(playerGUID) and data.id == playerGUID then
				isSelf = true
			end
			row._isSelf = isSelf
			local isList = win.metadata and (win.metadata.is_modelist or win.metadata.is_setlist)
			local styleKey = secretKey(data.class) .. "|" .. secretKey(data.spellschool) .. "|" .. secretKey(data.color) .. "|" .. tostring(visibleIndex % 2) .. "|" .. tostring(styleVersion) .. "|" .. tostring(win.metadata.isspelllist) .. "|" .. tostring(isSelf) .. "|" .. tostring(p.highlightself) .. "|" .. tostring(isList)
			if row._styleKey ~= styleKey then
				row._styleKey = styleKey
				setRowStyle(row, data, win, p, row._hasIcon)
			end

			local label = data.label
			if win.metadata.showspots and Skada.db.profile.showranks and not data.ignore
				and not issecretvalue(label) then
				label = ("%2u. %s"):format(nr, label)
			end
			setTextIfChanged(row.label, label, issecretvalue(label))

			local valuetext = singleValueText(data, singleSpec)
			local valuetextSecret = issecretvalue(valuetext)
			if #spec == 0 then
				local valueColumn = ensureColumn(row, 3)
				valueColumn:SetFont(frame._fontPath or "Fonts\\FRIZQT__.TTF", frame._fontSize or 13, frame._fontFlags or "")
				valueColumn:ClearAllPoints()
				valueColumn:SetPoint("RIGHT", row, "RIGHT", -COLUMN_RIGHT_PAD, 0)
				valueColumn:SetJustifyH("RIGHT")
				for i2 = 1, 3 do
					local fs = row.columns[i2]
					if fs then
						if i2 == 3 then
							setTextIfChanged(fs, valuetext, valuetextSecret)
							if not fs:IsShown() then fs:Show() end
						else
							setTextIfChanged(fs, "", false)
							if fs:IsShown() then fs:Hide() end
						end
					end
				end
				local valueWidth = COLUMN_WIDTH
				local okWidth, measured = pcall(valueColumn.GetStringWidth, valueColumn)
				if okWidth and type(measured) == "number" and not issecretvalue(measured) and measured > 0 then
					valueWidth = max(COLUMN_WIDTH, measured + 6)
				end
				local rowWidth = row:GetWidth() or 0
				if rowWidth > 0 then
					local available = max(COLUMN_WIDTH, rowWidth - (row.iconSize or 0) - COLUMN_RIGHT_PAD - 4)
					valueWidth = min(valueWidth, available)
				end
				valueColumn:SetWidth(valueWidth)
				if not row._singleText then
					row._singleText = true
					row.label:ClearAllPoints()
					row.label:SetPoint("LEFT", row, "LEFT", (row.iconSize or 0) + 2, 0)
					row.label:SetPoint("RIGHT", row.columns[3], "LEFT", -2, 0)
				end
			else
				if row._singleText then
					row._singleText = nil
					row._specKey = nil
					layoutRowText(row, frame, spec, p, row._hasIcon)
					row._specKey = specKey
				end
				local firstSlot = 4 - #spec
				for si = 1, #spec do
					local slot = firstSlot + si - 1
					local fs = row.columns[slot]
					if fs then
						local key = spec[si].value
						setTextIfChanged(fs, data[key], issecretvalue(data[key]))
					end
				end
			end

			local value = data.value
			if type(value) ~= "number" or issecretvalue(value) then
				local fallback = data.totalAmount
				if type(fallback) ~= "number" or issecretvalue(fallback) then fallback = data.amount end
				if type(fallback) == "number" and not issecretvalue(fallback) then
					value = fallback
				else
					value = (win.metadata.is_modelist or win.metadata.is_setlist) and maxvalue or 0
				end
			end
			local overkill = data.overkill
			local overhealing = data.overhealing
			local over, overColor = 0
			if type(overkill) == "number" and not issecretvalue(overkill) and overkill > 0 then
				over = overkill
				local c = p.overkillcolor or { r = 0.90, g = 0.20, b = 0.15, a = 0.68 }
				overColor = { c.r, c.g, c.b, c.a or 0.68 }
			elseif type(overhealing) == "number" and not issecretvalue(overhealing) and overhealing > 0 then
				over = overhealing
				local c = p.overhealingcolor or { r = 0.25, g = 0.62, b = 1.00, a = 0.58 }
				overColor = { c.r, c.g, c.b, c.a or 0.58 }
			end
			if over > value then over = value end
			local effective = max(0, value - over)
			local ratio = max(0, min(1, effective / maxvalue))
			local inset = p.barinset or 0
			local usable = max(0, frame:GetWidth() - inset * 2)
			if row._fillVersion ~= fillVersion then
				row._fillVersion = fillVersion
				row.fill:ClearAllPoints()
				if p.barorientation == 2 then
					row.fill:SetPoint("TOPRIGHT", row, "TOPRIGHT", -inset, -inset)
					row.fill:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -inset, inset)
				else
					row.fill:SetPoint("TOPLEFT", row, "TOPLEFT", inset, -inset)
					row.fill:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", inset, inset)
				end
			end
			local targetWidth = max(1, usable * ratio)
			if p.smoothing and not frame._resizing and row._currentWidth then
				if math.abs(row._currentWidth - targetWidth) > 0.5 then
					row._targetWidth = targetWidth
					ensureAnimator(frame)
				else
					row._targetWidth = nil
				end
			else
				row._targetWidth = nil
				row._currentWidth = targetWidth
				row.fill:SetWidth(targetWidth)
			end
			if over > 0 and not (win.metadata and (win.metadata.is_modelist or win.metadata.is_setlist)) then
				row.overfill:ClearAllPoints()
				if p.barorientation == 2 then
					row.overfill:SetPoint("RIGHT", row.fill, "LEFT", 0, 0)
				else
					row.overfill:SetPoint("LEFT", row.fill, "RIGHT", 0, 0)
				end
				row.overfill:SetPoint("TOP", row, "TOP", 0, -inset)
				row.overfill:SetPoint("BOTTOM", row, "BOTTOM", 0, inset)
				row.overfill:SetWidth(max(1, usable * (over / maxvalue)))
				row.overfill:SetVertexColor(overColor[1], overColor[2], overColor[3], overColor[4])
				row.overfill:Show()
			else
				row.overfill:Hide()
			end

			local index = row._visibleIndex
			local y = (index - 1) * step
			if row._targetY ~= y or row._growup ~= p.reversegrowth then
				local grew = p.reversegrowth and true or false
				row._targetY = y
				row._growup = grew
				if p.animaterows == false or frame._resizing or frame._skipAnimation or not row._currentY or not row:IsShown() then
					row._currentY = y
					row._anim = nil
					anchorRow(row, frame, y, grew)
				else
					row._anim = { fromY = row._currentY, toY = y, elapsed = 0 }
					ensureAnimator(frame)
				end
			end
			if row:GetHeight() ~= frame.rowHeight then row:SetHeight(frame.rowHeight) end
			if not row:IsShown() then row:Show() end
			local showSpark = p.spark and not data.ignore and not sparkPlaced
				and not (win.metadata and (win.metadata.is_modelist or win.metadata.is_setlist))
			if showSpark then
				local height = frame.rowHeight or 22
				if not row.sparkGlow then
					row.sparkGlow = row:CreateTexture(nil, "OVERLAY")
					row.sparkGlow:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
					row.sparkGlow:SetBlendMode("ADD")
				end
				if not row.spark then
					row.spark = row:CreateTexture(nil, "OVERLAY")
					row.spark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
					row.spark:SetBlendMode("ADD")
				end
				local sc = p.sparkcolor or { r = 1, g = 1, b = 1, a = 1 }
				row.spark:SetVertexColor(sc.r, sc.g, sc.b, sc.a or 1)
				local gc = p.sparkglowcolor or { r = 0.55, g = 0.78, b = 1.00, a = 1 }
				row.sparkGlow:SetVertexColor(gc.r, gc.g, gc.b, gc.a or 1)
				row.spark:SetHeight(height * 3.6)
				row.spark:SetWidth(height * 1.35)
				row.spark:SetAlpha(1)
				row.spark:ClearAllPoints()
				local sparkEdge = (row.overfill:IsShown() and row.overfill or row.fill)
				row.spark:SetPoint("CENTER", sparkEdge, p.barorientation == 2 and "LEFT" or "RIGHT", 0, 0)
				row.spark:Show()
				row.sparkGlow:SetHeight(height * 5.0)
				row.sparkGlow:SetWidth(height * 2.7)
				row.sparkGlow:SetAlpha(0.34)
				row.sparkGlow:ClearAllPoints()
				local glowEdge = (row.overfill:IsShown() and row.overfill or row.fill)
				row.sparkGlow:SetPoint("CENTER", glowEdge, p.barorientation == 2 and "LEFT" or "RIGHT", 0, 0)
				row.sparkGlow:Show()
				frame._sparkRow = row
				sparkPlaced = true
			else
				if row.spark then row.spark:Hide() end
				if row.sparkGlow then row.sparkGlow:Hide() end
			end

			if not data.ignore then nr = nr + 1 end
		end
	end

	for _, row in ipairs(frame.rows) do
		if not kept[row] then
			releaseRow(frame, row)
		end
	end
	local active = {}
	for row in pairs(kept) do active[#active + 1] = row end
	frame.rows = active
	frame._skipAnimation = nil
	if frame._sparkRow then ensureAnimator(frame) end
	refreshInspector(win)
end

function mod:Dump(win)
	win = win or Skada._lastActiveWindow or Skada:GetWindows()[1]
	local frame = win and win.bargroup
	if not frame then
		Skada:Print("Bar diagnostic: no active bar window.")
		return
	end
	Skada:Print(("Bar diagnostic: display=%s rows=%d frame=%sx%s scale=%s effective=%s dbScale=%s"):format(
		tostring(win.db.display), #(frame.rows or {}), tostring(frame:GetWidth()), tostring(frame:GetHeight()),
		tostring(frame:GetScale()), tostring(frame:GetEffectiveScale()), tostring(win.db.scale)))
	for i, row in ipairs(frame.rows or {}) do
		local text = row.label:GetText()
		local textDesc
		if issecretvalue(text) then textDesc = "<secret>"
		elseif type(text) == "string" then textDesc = ("%q"):format(text)
		else textDesc = tostring(text) end
		local data = row.spellData
		local dataLabel = data and data.label
		local dataDesc
		if issecretvalue(dataLabel) then dataDesc = "<secret>"
		elseif type(dataLabel) == "string" then dataDesc = ("%q"):format(dataLabel)
		else dataDesc = tostring(dataLabel) end
		local r, g, b, a = row.label:GetTextColor()
		local sw = "?"
		pcall(function() sw = row.label:GetStringWidth() end)
		Skada:Print(("row %d id=%s text=%s data=%s shown=%s label=%sx%s at %s,%s stringW=%s alpha=%s color=%.2f/%.2f/%.2f/%.2f y=%s targetY=%s anim=%s"):format(
			i, tostring(row.id), textDesc, dataDesc, tostring(row.label:IsShown()),
			tostring(row.label:GetWidth()), tostring(row.label:GetHeight()),
			tostring(row.label:GetLeft()), tostring(row.label:GetTop()), tostring(sw), tostring(row.label:GetAlpha()),
			r, g, b, a, tostring(row._currentY), tostring(row._targetY), tostring(row._anim ~= nil)))
	end
end

function mod:ApplySettings(win)
	mod:Layout(win)
	mod:Update(win)
end

function mod:Show(win)
	if win.bargroup then
		win.bargroup:Show()
		mod:Layout(win)
		mod:Update(win)
		refreshInspector(win)
	end
end

function mod:Hide(win)
	if win.bargroup then
		stopAnimator(win.bargroup)
		if win.bargroup._peek then stopLensPeek(win.bargroup) end
		if win.bargroup.inspector then win.bargroup.inspector:Hide() end
		win.bargroup:Hide()
	end
end

function mod:IsShown(win)
	return win.bargroup and win.bargroup:IsShown() or false
end

function mod:OnMouseWheel(win, frame, direction)
	local g = win.bargroup
	if not g then return end
	local visible = visibleRowCount(g)
	local sticky, scroll = splitStickyRows(win, getRenderDataset(win, false))
	local scrollVisible = max(0, visible - #sticky)
	local maxOffset = max(0, #scroll - scrollVisible)
	if direction == 1 then
		g.offset = max(0, (g.offset or 0) - 1)
	elseif direction == -1 then
		g.offset = min(maxOffset, (g.offset or 0) + 1)
	end
	-- Scrolling changes the dataset slice under each row. Recycle the visible
	-- rows so no stale anchors or text survive the offset change.
	for _, row in ipairs(g.rows or {}) do
		row:Hide()
		row.id = nil
		row._anim = nil
		g.rowPool[#g.rowPool + 1] = row
	end
	g.rows = {}
	g.rowById = {}
	mod:Update(win)
end

function mod:AddDisplayOptions(win, options)
	if Skada.AddBarDisplayOptions then
		Skada.AddBarDisplayOptions(win, options)
	else
		options.frameoptions = Skada:FrameSettings(win.db, true)
	end
end

