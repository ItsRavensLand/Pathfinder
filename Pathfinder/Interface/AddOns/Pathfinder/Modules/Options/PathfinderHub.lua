----------------------------------------------------------------------
-- PathfinderHub — Unified Obsidian Settings Hub (NerdsDock Theme)
-- Combines Questie + TomTom + Leatrix Maps + Pathfinder Ore Veins
-- into ONE sleek, tabbed Obsidian HUD window + NerdsDock pill.
-- WotLK 3.3.5a (Interface: 30300, Lua 5.1)
----------------------------------------------------------------------

local PH = {}
_G.PathfinderHub = PH

local floor, max, min = math.floor, math.max, math.min
local format = string.format
local tinsert = table.insert

local WHITE_TEX = "Interface\\Buttons\\WHITE8X8"
local BACKDROP_SHELL = {
	bgFile   = WHITE_TEX,
	edgeFile = WHITE_TEX,
	tile     = false,
	edgeSize = 1,
	insets   = { left = 0, right = 0, top = 0, bottom = 0 },
}

-- Unified Obsidian HUD Helpers (Matches NerdsDock / WGAlarm / LivePing)

local cachedFont = nil
local function GetHUDFont()
	if cachedFont then return cachedFont end
	if _G.ElvUI and type(_G.ElvUI) == "table" then
		local E = _G.ElvUI[1]
		if E and E.media and E.media.normFont then
			cachedFont = E.media.normFont
			return cachedFont
		end
	end
	local probe = UIParent:CreateFontString(nil, "OVERLAY")
	if probe:SetFont("Interface\\AddOns\\ElvUI\\Media\\Fonts\\PTSansNarrow.ttf", 11, "") then
		probe:Hide()
		cachedFont = "Interface\\AddOns\\ElvUI\\Media\\Fonts\\PTSansNarrow.ttf"
		return cachedFont
	end
	probe:Hide()
	cachedFont = "Fonts\\ARIALN.TTF"
	return cachedFont
end

local function SetHUDFont(fs, size)
	fs:SetFont(GetHUDFont(), size or 11, "")
	fs:SetShadowOffset(1, -1)
	fs:SetShadowColor(0, 0, 0, 0.85)
end

local function GetClassRGB()
	local _, cf = UnitClass("player")
	if cf == "PRIEST" then
		if GetTalentTabInfo then
			local _, _, p1 = GetTalentTabInfo(1)
			local _, _, p2 = GetTalentTabInfo(2)
			local _, _, p3 = GetTalentTabInfo(3)
			if (p3 or 0) > (p1 or 0) and (p3 or 0) > (p2 or 0) then
				return 0.68, 0.42, 0.98
			end
		end
		return 0.96, 0.76, 0.26
	end
	local cc = cf and RAID_CLASS_COLORS and RAID_CLASS_COLORS[cf]
	if cc then return cc.r, cc.g, cc.b end
	return 0.28, 0.74, 0.98
end

local function ApplyHUDShell(f)
	f:SetBackdrop(BACKDROP_SHELL)
	f:SetBackdropColor(0.042, 0.046, 0.060, 0.97)
	f:SetBackdropBorderColor(0.14, 0.15, 0.19, 1)

	local grad = f:CreateTexture(nil, "BACKGROUND")
	grad:SetPoint("TOPLEFT", 1, -1)
	grad:SetPoint("BOTTOMRIGHT", -1, 1)
	grad:SetTexture(WHITE_TEX)
	grad:SetGradientAlpha("VERTICAL", 0.030, 0.033, 0.046, 0.96, 0.064, 0.070, 0.092, 0.97)

	local r, g, b = GetClassRGB()
	local glow = f:CreateTexture(nil, "BORDER")
	glow:SetHeight(32)
	glow:SetPoint("TOPLEFT", 1, -1)
	glow:SetPoint("TOPRIGHT", -1, -1)
	glow:SetTexture(WHITE_TEX)
	glow:SetGradientAlpha("VERTICAL", r, g, b, 0.0, r, g, b, 0.14)
	f._glow = glow

	local stripe = f:CreateTexture(nil, "OVERLAY")
	stripe:SetHeight(2)
	stripe:SetPoint("TOPLEFT", 0, 0)
	stripe:SetPoint("TOPRIGHT", 0, 0)
	stripe:SetTexture(WHITE_TEX)
	stripe:SetVertexColor(r, g, b, 0.95)
	f._accentLine = stripe
end

local function MakeGhostBtn(parent, w, h, label, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(w, h)
	local bg = b:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints(b)
	bg:SetTexture(WHITE_TEX)
	bg:SetVertexColor(1, 1, 1, 0.05)
	b._bg = bg

	local ul = b:CreateTexture(nil, "OVERLAY")
	ul:SetHeight(2)
	ul:SetPoint("BOTTOMLEFT", 2, 0)
	ul:SetPoint("BOTTOMRIGHT", -2, 0)
	ul:SetTexture(WHITE_TEX)
	ul:Hide()
	b._ul = ul

	local fs = b:CreateFontString(nil, "OVERLAY")
	SetHUDFont(fs, 10)
	fs:SetPoint("CENTER", 0, 0)
	fs:SetText(label)
	fs:SetTextColor(0.82, 0.85, 0.91)
	b.fs = fs

	function b:SetActive(active)
		self._active = active
		local r, g, bc = GetClassRGB()
		if active then
			self._bg:SetVertexColor(r, g, bc, 0.22)
			self.fs:SetTextColor(1, 1, 1)
			self._ul:SetVertexColor(r, g, bc, 0.95)
			self._ul:Show()
		else
			self._bg:SetVertexColor(1, 1, 1, 0.05)
			self.fs:SetTextColor(0.76, 0.80, 0.86)
			self._ul:Hide()
		end
	end

	b:SetScript("OnEnter", function(self)
		if not self._active then
			self._bg:SetVertexColor(1, 1, 1, 0.11)
			self.fs:SetTextColor(1, 1, 1)
		end
	end)
	b:SetScript("OnLeave", function(self)
		if not self._active then
			self._bg:SetVertexColor(1, 1, 1, 0.05)
			self.fs:SetTextColor(0.76, 0.80, 0.86)
		end
	end)
	b:SetScript("OnClick", onClick)
	return b
end

local function MakeSwitchRow(parent, y, labelText, subText, getFn, setFn, refreshAll)
	local row = CreateFrame("Frame", nil, parent)
	row:SetSize(400, 26)
	row:SetPoint("TOPLEFT", 12, y)

	local bg = row:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints(row)
	bg:SetTexture(WHITE_TEX)
	bg:SetVertexColor(1, 1, 1, 0.015)

	local sep = row:CreateTexture(nil, "BORDER")
	sep:SetHeight(1)
	sep:SetPoint("BOTTOMLEFT", 0, 0)
	sep:SetPoint("BOTTOMRIGHT", 0, 0)
	sep:SetTexture(WHITE_TEX)
	sep:SetVertexColor(1, 1, 1, 0.035)

	local lbl = row:CreateFontString(nil, "OVERLAY")
	SetHUDFont(lbl, 10.5)
	lbl:SetPoint("LEFT", 6, 0)
	lbl:SetTextColor(0.86, 0.89, 0.94)
	lbl:SetText(labelText)

	if subText and subText ~= "" then
		local sub = row:CreateFontString(nil, "OVERLAY")
		SetHUDFont(sub, 9)
		sub:SetPoint("LEFT", lbl, "RIGHT", 6, 0)
		sub:SetTextColor(0.50, 0.54, 0.62)
		sub:SetText(subText)
	end

	local sw = CreateFrame("Button", nil, row)
	sw:SetSize(52, 19)
	sw:SetPoint("RIGHT", -4, 0)

	local sBg = sw:CreateTexture(nil, "BACKGROUND")
	sBg:SetAllPoints(sw)
	sBg:SetTexture(WHITE_TEX)
	sw._bg = sBg

	local dot = sw:CreateTexture(nil, "ARTWORK")
	dot:SetSize(5, 5)
	dot:SetPoint("LEFT", 8, 0)
	dot:SetTexture(WHITE_TEX)
	sw._dot = dot

	local sFs = sw:CreateFontString(nil, "OVERLAY")
	SetHUDFont(sFs, 9.5)
	sFs:SetPoint("LEFT", dot, "RIGHT", 6, 0)
	sw._fs = sFs

	function sw:SetState(on)
		self._on = on and true or false
		if self._on then
			self._bg:SetVertexColor(0.10, 0.34, 0.19, 0.44)
			self._dot:SetVertexColor(0.28, 0.92, 0.50, 1)
			self._fs:SetText("ON")
			self._fs:SetTextColor(0.55, 0.96, 0.68)
		else
			self._bg:SetVertexColor(1, 1, 1, 0.045)
			self._dot:SetVertexColor(0.46, 0.50, 0.58, 1)
			self._fs:SetText("OFF")
			self._fs:SetTextColor(0.58, 0.62, 0.70)
		end
	end

	sw:SetScript("OnEnter", function(self)
		if self._on then
			self._bg:SetVertexColor(0.14, 0.44, 0.25, 0.56)
		else
			self._bg:SetVertexColor(1, 1, 1, 0.10)
		end
	end)
	sw:SetScript("OnLeave", function(self)
		self:SetState(self._on)
	end)
	sw:SetScript("OnClick", function()
		local cur = getFn()
		setFn(not cur)
		refreshAll()
	end)

	row.Refresh = function()
		sw:SetState(getFn())
	end
	return row
end

local function MakeStepperRow(parent, y, labelText, getFn, setFn, step, minV, maxV, fmtFn, refreshAll)
	local row = CreateFrame("Frame", nil, parent)
	row:SetSize(400, 26)
	row:SetPoint("TOPLEFT", 12, y)

	local bg = row:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints(row)
	bg:SetTexture(WHITE_TEX)
	bg:SetVertexColor(1, 1, 1, 0.015)

	local sep = row:CreateTexture(nil, "BORDER")
	sep:SetHeight(1)
	sep:SetPoint("BOTTOMLEFT", 0, 0)
	sep:SetPoint("BOTTOMRIGHT", 0, 0)
	sep:SetTexture(WHITE_TEX)
	sep:SetVertexColor(1, 1, 1, 0.035)

	local lbl = row:CreateFontString(nil, "OVERLAY")
	SetHUDFont(lbl, 10.5)
	lbl:SetPoint("LEFT", 6, 0)
	lbl:SetTextColor(0.86, 0.89, 0.94)
	lbl:SetText(labelText)

	local plus = MakeGhostBtn(row, 22, 19, "+", function()
		local v = tonumber(getFn()) or minV
		v = min(maxV, floor((v + step) * 100 + 0.5) / 100)
		setFn(v)
		refreshAll()
	end)
	plus:SetPoint("RIGHT", -4, 0)

	local valFS = row:CreateFontString(nil, "OVERLAY")
	SetHUDFont(valFS, 10)
	valFS:SetWidth(46)
	valFS:SetJustifyH("CENTER")
	valFS:SetPoint("RIGHT", plus, "LEFT", -2, 0)
	valFS:SetTextColor(0.95, 0.97, 1.0)

	local minus = MakeGhostBtn(row, 22, 19, "-", function()
		local v = tonumber(getFn()) or minV
		v = max(minV, floor((v - step) * 100 + 0.5) / 100)
		setFn(v)
		refreshAll()
	end)
	minus:SetPoint("RIGHT", valFS, "LEFT", -2, 0)

	row.Refresh = function()
		local v = tonumber(getFn()) or minV
		valFS:SetText(fmtFn(v))
	end
	return row
end

-- Safe Subsystem Helpers --------------------------------------------

local function GetQuestieMod(name)
	if QuestieLoader and QuestieLoader.ImportModule then
		local ok, mod = pcall(QuestieLoader.ImportModule, QuestieLoader, name)
		if ok then return mod end
	end
	return nil
end

local function LeaGet(field)
	return _G.LeaMapsLC and _G.LeaMapsLC[field] == "On"
end

local function LeaToggle(field)
	if _G.LeaMapsCB and _G.LeaMapsCB[field] and _G.LeaMapsCB[field].Click then
		local cb = _G.LeaMapsCB[field]
		cb:SetChecked(_G.LeaMapsLC and _G.LeaMapsLC[field] == "On")
		cb:Click()
	elseif _G.LeaMapsLC then
		_G.LeaMapsLC[field] = (_G.LeaMapsLC[field] == "On") and "Off" or "On"
	end
end

local function LeaGetNum(field, fallback)
	return (_G.LeaMapsLC and tonumber(_G.LeaMapsLC[field])) or fallback
end

local function LeaSetNum(field, val)
	if _G.LeaMapsCB and _G.LeaMapsCB[field] and _G.LeaMapsCB[field].SetValue then
		_G.LeaMapsCB[field]:SetValue(val)
	elseif _G.LeaMapsLC then
		_G.LeaMapsLC[field] = val
	end
end

local function TomGet(section, key, fallback)
	if TomTom and TomTom.db and TomTom.db.profile and TomTom.db.profile[section] then
		local v = TomTom.db.profile[section][key]
		if v ~= nil then return v end
	end
	return fallback
end

local function TomSet(section, key, val, refreshKind)
	if not (TomTom and TomTom.db and TomTom.db.profile and TomTom.db.profile[section]) then return end
	TomTom.db.profile[section][key] = val
	if refreshKind == "arrow" and TomTom.ShowHideCrazyArrow then
		TomTom:ShowHideCrazyArrow()
	elseif refreshKind == "block" and TomTom.ShowHideCoordBlock then
		TomTom:ShowHideCoordBlock()
	elseif refreshKind == "reload" and TomTom.ReloadOptions then
		TomTom:ReloadOptions()
	end
end

-- Hub Window Construction -------------------------------------------

local hubFrame = nil
local pillFrame = nil
local activeTab = "quests"

function PH:RefreshActiveTab()
	if not hubFrame or not hubFrame:IsShown() then return end

	local r, g, b = GetClassRGB()
	if hubFrame._accentLine then hubFrame._accentLine:SetVertexColor(r, g, b, 0.95) end
	if hubFrame._glow then hubFrame._glow:SetGradientAlpha("VERTICAL", r, g, b, 0.0, r, g, b, 0.14) end

	for key, btn in pairs(hubFrame.tabBtns) do
		btn:SetActive(key == activeTab)
	end
	for key, page in pairs(hubFrame.pages) do
		if key == activeTab then
			page:Show()
			if page.Refresh then page.Refresh() end
		else
			page:Hide()
		end
	end
	self:RefreshPill()
end

local function BuildQuestsPage(parent)
	local page = CreateFrame("Frame", nil, parent)
	page:SetAllPoints(parent)
	local controls = {}
	local function R() PH:RefreshActiveTab() end

	local function QProf() return Questie and Questie.db and Questie.db.profile end
	local function ToggleQNotes(val)
		local QQ = GetQuestieMod("QuestieQuest")
		if QQ and QQ.ToggleNotes then QQ:ToggleNotes(val) end
	end

	local y = -68
	local function AddSw(lbl, sub, getFn, setFn)
		tinsert(controls, MakeSwitchRow(page, y, lbl, sub, getFn, setFn, R))
		y = y - 27
	end

	AddSw("Enable Questie", "master switch",
		function() local p = QProf(); return p and p.enabled end,
		function(v) local p = QProf(); if p then p.enabled = v; ToggleQNotes(v) end end)

	AddSw("World Map Quest Icons", "",
		function() local p = QProf(); return p and p.enableMapIcons end,
		function(v) local p = QProf(); if p then p.enableMapIcons = v; ToggleQNotes(v) end end)

	AddSw("Minimap Quest Icons", "",
		function() local p = QProf(); return p and p.enableMiniMapIcons end,
		function(v) local p = QProf(); if p then p.enableMiniMapIcons = v; ToggleQNotes(v) end end)

	AddSw("Quest Tracker", "",
		function() local p = QProf(); return p and p.trackerEnabled end,
		function(v)
			local QT = GetQuestieMod("QuestieTracker")
			if QT then if v then QT:Enable() else QT:Disable() end end
		end)

	AddSw("Lock Quest Tracker", "",
		function() local p = QProf(); return p and p.trackerLocked end,
		function(v)
			local p = QProf()
			if p then
				p.trackerLocked = v
				local QT = GetQuestieMod("QuestieTracker")
				if QT and QT.Update then QT:Update() end
			end
		end)

	AddSw("Auto-Accept Quests", "hold Shift to skip",
		function() local p = QProf(); return p and p.autoaccept end,
		function(v) local p = QProf(); if p then p.autoaccept = v end end)

	AddSw("Auto-Turn-In Quests", "auto complete",
		function() local p = QProf(); return p and p.autocomplete end,
		function(v) local p = QProf(); if p then p.autocomplete = v end end)

	AddSw("Obsidian Icons", "Questie + TomTom + Map style",
		function() return Questie and Questie.IsObsidianIcons and Questie:IsObsidianIcons() end,
		function(v) if Questie and Questie.ApplyIconPack then Questie:ApplyIconPack(v) end end)

	AddSw("Quest Tooltips", "show objectives on hover",
		function() local p = QProf(); return p and p.enableTooltips end,
		function(v) local p = QProf(); if p then p.enableTooltips = v end end)

	tinsert(controls, MakeStepperRow(page, y, "World Map Icon Scale",
		function() local p = QProf(); return (p and p.globalScale) or 0.7 end,
		function(v)
			local p = QProf()
			if p then
				p.globalScale = v
				local QM = GetQuestieMod("QuestieMap")
				if QM and QM.RescaleIcons then QM:RescaleIcons() end
				if TomTom and TomTom.RescaleWorldMapPins then TomTom:RescaleWorldMapPins() end
			end
		end, 0.1, 0.3, 2.0, function(v) return format("%d%%", floor(v * 100 + 0.5)) end, R))
	y = y - 27

	tinsert(controls, MakeStepperRow(page, y, "Minimap Icon Scale",
		function() local p = QProf(); return (p and p.globalMiniMapScale) or 0.7 end,
		function(v)
			local p = QProf()
			if p then
				p.globalMiniMapScale = v
				local QM = GetQuestieMod("QuestieMap")
				if QM and QM.RescaleIcons then QM:RescaleIcons() end
				if TomTom and TomTom.RescaleWorldMapPins then TomTom:RescaleWorldMapPins() end
			end
		end, 0.1, 0.3, 2.0, function(v) return format("%d%%", floor(v * 100 + 0.5)) end, R))

	-- Footer quick actions
	local b1 = MakeGhostBtn(page, 84, 21, "Journey", function()
		local QS = GetQuestieMod("QuestieSlash")
		if QS and QS.HandleCommands then QS.HandleCommands("journey") end
	end)
	b1:SetPoint("BOTTOMLEFT", 12, 10)

	local b2 = MakeGhostBtn(page, 98, 21, "Reset Tracker", function()
		local QT = GetQuestieMod("QuestieTracker")
		if QT and QT.ResetLocation then QT:ResetLocation(); if QT.Update then QT:Update() end end
	end)
	b2:SetPoint("LEFT", b1, "RIGHT", 6, 0)

	local b3 = MakeGhostBtn(page, 106, 21, "Full Questie...", function()
		local QS = GetQuestieMod("QuestieSlash")
		if QS and QS.HandleCommands then QS.HandleCommands("") end
	end)
	b3:SetPoint("BOTTOMRIGHT", -12, 10)

	page.Refresh = function()
		for i = 1, #controls do controls[i].Refresh() end
	end
	page:Hide()
	return page
end

local function BuildArrowPage(parent)
	local page = CreateFrame("Frame", nil, parent)
	page:SetAllPoints(parent)
	local controls = {}
	local function R() PH:RefreshActiveTab() end

	local y = -68
	local function AddSw(lbl, sub, getFn, setFn)
		tinsert(controls, MakeSwitchRow(page, y, lbl, sub, getFn, setFn, R))
		y = y - 27
	end

	AddSw("Enable Waypoint Arrow", "TomTom Crazy Arrow",
		function() return TomGet("arrow", "enable", true) end,
		function(v) TomSet("arrow", "enable", v, "arrow") end)

	AddSw("Lock Arrow Position", "prevent accidental drag",
		function() return TomGet("arrow", "lock", false) end,
		function(v) TomSet("arrow", "lock", v, "arrow") end)

	AddSw("Auto-Point New Waypoints", "",
		function() return TomGet("arrow", "autoqueue", true) end,
		function(v) TomSet("arrow", "autoqueue", v) end)

	AddSw("Auto-Switch to Closest", "",
		function() return TomGet("arrow", "setclosest", true) end,
		function(v) TomSet("arrow", "setclosest", v) end)

	AddSw("Show Arrival ETA", "time remaining",
		function() return TomGet("arrow", "showtta", true) end,
		function(v) TomSet("arrow", "showtta", v, "arrow") end)

	AddSw("Show Coordinate Block", "floating player coords",
		function() return TomGet("block", "enable", true) end,
		function(v) TomSet("block", "enable", v, "block") end)

	AddSw("Lock Coordinate Block", "",
		function() return TomGet("block", "lock", false) end,
		function(v) TomSet("block", "lock", v, "block") end)

	AddSw("Obsidian Arrow & Pins", "custom 3D chevron + pins",
		function() return Questie and Questie.IsObsidianIcons and Questie:IsObsidianIcons() end,
		function(v) if Questie and Questie.ApplyIconPack then Questie:ApplyIconPack(v) end end)

	AddSw("Map & Minimap Waypoints", "",
		function() return TomGet("worldmap", "enable", true) and TomGet("minimap", "enable", true) end,
		function(v)
			TomSet("worldmap", "enable", v)
			TomSet("minimap", "enable", v, "reload")
		end)

	tinsert(controls, MakeStepperRow(page, y, "Arrow Scale",
		function() return TomGet("arrow", "scale", 1.0) end,
		function(v) TomSet("arrow", "scale", v, "arrow") end,
		0.1, 0.5, 2.0, function(v) return format("%d%%", floor(v * 100 + 0.5)) end, R))
	y = y - 27

	tinsert(controls, MakeStepperRow(page, y, "Clear Distance (Arrival)",
		function() return TomGet("arrow", "arrival", 15) end,
		function(v) TomSet("arrow", "arrival", floor(v + 0.5)) end,
		5, 5, 60, function(v) return format("%d yd", floor(v + 0.5)) end, R))

	local b1 = MakeGhostBtn(page, 108, 21, "Clear Waypoints", function()
		if SlashCmdList and SlashCmdList["TOMTOM_WAY"] then
			SlashCmdList["TOMTOM_WAY"]("reset all")
		end
	end)
	b1:SetPoint("BOTTOMLEFT", 12, 10)

	local b2 = MakeGhostBtn(page, 94, 21, "Reset Arrow", function()
		if TomTomCrazyArrow then
			TomTomCrazyArrow:ClearAllPoints()
			TomTomCrazyArrow:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
		end
	end)
	b2:SetPoint("LEFT", b1, "RIGHT", 6, 0)

	local b3 = MakeGhostBtn(page, 106, 21, "Full TomTom...", function()
		if TomTom and TomTom.OpenConfig then
			TomTom:OpenConfig()
		elseif SlashCmdList and SlashCmdList["TOMTOM"] then
			SlashCmdList["TOMTOM"]("")
		end
	end)
	b3:SetPoint("BOTTOMRIGHT", -12, 10)

	page.Refresh = function()
		for i = 1, #controls do controls[i].Refresh() end
	end
	page:Hide()
	return page
end

local function BuildMapPage(parent)
	local page = CreateFrame("Frame", nil, parent)
	page:SetAllPoints(parent)
	local controls = {}
	local function R() PH:RefreshActiveTab() end

	local y = -68
	local function AddLeaSw(lbl, sub, field)
		tinsert(controls, MakeSwitchRow(page, y, lbl, sub,
			function() return LeaGet(field) end,
			function() LeaToggle(field) end, R))
		y = y - 27
	end

	AddLeaSw("Reveal Unexplored Map", "clear fog of war", "RevealMaps")
	AddLeaSw("Tint Unexplored Areas", "subtle color tint", "RevTint")
	AddLeaSw("Unlock & Move World Map", "drag map edges", "UnlockMapFrame")
	AddLeaSw("Show Map Coordinates", "player & cursor", "ShowCoords")
	AddLeaSw("Show Zone & Dungeon Levels", "", "ShowZoneLevels")
	AddLeaSw("Dungeons, Raids & Travel Icons", "", "ShowPointsOfInterest")
	AddLeaSw("Fade Map While Moving", "* reload", "SetMapOpacity")
	AddLeaSw("Class-Colored Group Icons", "* reload", "UseClassIcons")

	tinsert(controls, MakeStepperRow(page, y, "World Map Scale",
		function() return LeaGetNum("MapScale", 0.9) end,
		function(v) LeaSetNum("MapScale", v) end,
		0.1, 0.5, 1.5, function(v) return format("%d%%", floor(v * 100 + 0.5)) end, R))
	y = y - 27

	tinsert(controls, MakeStepperRow(page, y, "Opacity While Moving",
		function() return LeaGetNum("movingOpacity", 0.5) end,
		function(v) LeaSetNum("movingOpacity", v) end,
		0.1, 0.1, 1.0, function(v) return format("%d%%", floor(v * 100 + 0.5)) end, R))

	local b1 = MakeGhostBtn(page, 94, 21, "Toggle Map", function()
		if ToggleFrame and WorldMapFrame then ToggleFrame(WorldMapFrame) end
	end)
	b1:SetPoint("BOTTOMLEFT", 12, 10)

	local b2 = MakeGhostBtn(page, 82, 21, "Reload UI", function()
		ReloadUI()
	end)
	b2:SetPoint("LEFT", b1, "RIGHT", 6, 0)

	local b3 = MakeGhostBtn(page, 106, 21, "Full Leatrix...", function()
		if SlashCmdList and SlashCmdList["Leatrix_Maps"] then
			SlashCmdList["Leatrix_Maps"]("")
		end
	end)
	b3:SetPoint("BOTTOMRIGHT", -12, 10)

	page.Refresh = function()
		for i = 1, #controls do controls[i].Refresh() end
	end
	page:Hide()
	return page
end

local function BuildOresPage(parent)
	local page = CreateFrame("Frame", nil, parent)
	page:SetAllPoints(parent)
	local controls = {}
	local function R() PH:RefreshActiveTab() end

	local function OCfg()
		return PathfinderOreVeins and PathfinderOreVeins.GetConfig and PathfinderOreVeins.GetConfig()
	end
	local function RefreshOres()
		if PathfinderOreVeins and PathfinderOreVeins.RefreshAll then
			PathfinderOreVeins:RefreshAll(true)
		end
		R()
	end

	tinsert(controls, MakeSwitchRow(page, -68, "Enable Ore Veins Overlay", "World Map + Minimap",
		function() local c = OCfg(); return c and c.enabled end,
		function(v) local c = OCfg(); if c then c.enabled = v; RefreshOres() end end, R))

	tinsert(controls, MakeSwitchRow(page, -95, "Show Ores on Minimap", "click-through layer",
		function() local c = OCfg(); return c and c.minimap end,
		function(v) local c = OCfg(); if c then c.minimap = v; RefreshOres() end end, R))

	-- Minimap Style Segmented Strip
	local styRow = CreateFrame("Frame", nil, page)
	styRow:SetSize(400, 26)
	styRow:SetPoint("TOPLEFT", 12, -122)
	local styLbl = styRow:CreateFontString(nil, "OVERLAY")
	SetHUDFont(styLbl, 10.5)
	styLbl:SetPoint("LEFT", 6, 0)
	styLbl:SetTextColor(0.86, 0.89, 0.94)
	styLbl:SetText("Minimap Style")

	local styDefs = {
		{ key = "icons", lbl = "Icons",     w = 56 },
		{ key = "fade",  lbl = "CloseFade", w = 68 },
		{ key = "rings", lbl = "Rings",     w = 56 },
	}
	local styBtns = {}
	local prevS = nil
	for i = #styDefs, 1, -1 do
		local sd = styDefs[i]
		local b = MakeGhostBtn(styRow, sd.w, 19, sd.lbl, function()
			local c = OCfg()
			if c then c.miniStyle = sd.key; c.minimap = true; RefreshOres() end
		end)
		if prevS then b:SetPoint("RIGHT", prevS, "LEFT", -3, 0) else b:SetPoint("RIGHT", -4, 0) end
		b.key = sd.key
		styBtns[i] = b
		prevS = b
	end

	tinsert(controls, MakeStepperRow(page, -149, "Minimap Icon Opacity",
		function() local c = OCfg(); return (c and c.miniAlpha) or 0.70 end,
		function(v) local c = OCfg(); if c then c.miniAlpha = v; c.minimap = true; RefreshOres() end end,
		0.10, 0.10, 1.00, function(v) return format("%d%%", floor(v * 100 + 0.5)) end, R))

	-- Expansion Presets
	local preRow = CreateFrame("Frame", nil, page)
	preRow:SetSize(400, 24)
	preRow:SetPoint("TOPLEFT", 12, -180)
	local preLbl = preRow:CreateFontString(nil, "OVERLAY")
	SetHUDFont(preLbl, 9.5)
	preLbl:SetPoint("LEFT", 6, 0)
	preLbl:SetTextColor(0.56, 0.60, 0.68)
	preLbl:SetText("PRESETS")

	local preDefs = {
		{ lbl = "All",     mode = "all",     w = 42 },
		{ lbl = "WotLK",   mode = "wotlk",   w = 52 },
		{ lbl = "TBC",     mode = "tbc",     w = 44 },
		{ lbl = "Classic", mode = "classic", w = 54 },
		{ lbl = "None",    mode = "none",    w = 46 },
	}
	local prevP = nil
	for i = #preDefs, 1, -1 do
		local pd = preDefs[i]
		local b = MakeGhostBtn(preRow, pd.w, 19, pd.lbl, function()
			local c = OCfg()
			local cats = PathfinderOreVeins and PathfinderOreVeins.ORE_CATEGORIES
			if not (c and cats) then return end
			for _, cat in ipairs(cats) do
				if pd.mode == "all" then c.selected[cat.key] = true
				elseif pd.mode == "none" then c.selected[cat.key] = false
				else c.selected[cat.key] = (cat.tier == pd.mode) end
			end
			if pd.mode ~= "none" then c.enabled = true end
			RefreshOres()
		end)
		if prevP then b:SetPoint("RIGHT", prevP, "LEFT", -4, 0) else b:SetPoint("RIGHT", -4, 0) end
		prevP = b
	end

	-- 3-Column Compact Per-Ore Toggle Grid (with custom v2 .tga icons!)
	local oreBtns = {}
	local cats = PathfinderOreVeins and PathfinderOreVeins.ORE_CATEGORIES or {}
	for i = 1, #cats do
		local cat = cats[i]
		local col = (i - 1) % 3
		local row = floor((i - 1) / 3)
		local b = CreateFrame("Button", nil, page)
		b:SetSize(130, 22)
		b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		b:SetPoint("TOPLEFT", 12 + col * 135, -210 - row * 24)

		local bg = b:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints(b)
		bg:SetTexture(WHITE_TEX)
		b._bg = bg

		local bar = b:CreateTexture(nil, "ARTWORK")
		bar:SetSize(2, 16)
		bar:SetPoint("LEFT", 2, 0)
		bar:SetTexture(WHITE_TEX)
		b._bar = bar

		local ic = b:CreateTexture(nil, "ARTWORK")
		ic:SetSize(15, 15)
		ic:SetPoint("LEFT", 8, 0)
		ic:SetTexCoord(0, 1, 0, 1)
		if PathfinderOreVeins and PathfinderOreVeins.ResolveOreIcon then
			ic:SetTexture(PathfinderOreVeins.ResolveOreIcon(cat))
		end
		b._ic = ic

		local fs = b:CreateFontString(nil, "OVERLAY")
		SetHUDFont(fs, 10)
		fs:SetPoint("LEFT", ic, "RIGHT", 6, 0)
		fs:SetText(cat.label)
		b._fs = fs

		b:SetScript("OnClick", function(_, mouseBtn)
			local c = OCfg()
			if not c then return end
			if mouseBtn == "RightButton" then
				for _, c2 in ipairs(cats) do c.selected[c2.key] = (c2.key == cat.key) end
				c.enabled = true
			else
				c.selected[cat.key] = not c.selected[cat.key]
				if c.selected[cat.key] then c.enabled = true end
			end
			RefreshOres()
		end)
		b.cat = cat
		oreBtns[i] = b
	end

	local hint = page:CreateFontString(nil, "OVERLAY")
	SetHUDFont(hint, 9)
	hint:SetPoint("BOTTOMLEFT", 14, 14)
	hint:SetTextColor(0.50, 0.54, 0.62)
	hint:SetText("Left-Click: Toggle ore   •   Right-Click: Solo ore")

	page.Refresh = function()
		for i = 1, #controls do controls[i].Refresh() end
		local c = OCfg()
		local curStyle = (c and c.miniStyle) or "icons"
		for i = 1, #styBtns do
			styBtns[i]:SetActive(styBtns[i].key == curStyle)
		end
		local r, g, bc = GetClassRGB()
		for i = 1, #oreBtns do
			local b = oreBtns[i]
			local on = c and c.selected and c.selected[b.cat.key] == true
			if on then
				b._bg:SetVertexColor(r, g, bc, 0.14)
				b._bar:SetVertexColor(0.28, 0.92, 0.50, 0.95)
				b._ic:SetDesaturated(false)
				b._ic:SetAlpha(1)
				b._fs:SetTextColor(0.94, 0.96, 1.0)
			else
				b._bg:SetVertexColor(1, 1, 1, 0.025)
				b._bar:SetVertexColor(0.32, 0.35, 0.42, 0.45)
				b._ic:SetDesaturated(true)
				b._ic:SetAlpha(0.42)
				b._fs:SetTextColor(0.48, 0.52, 0.60)
			end
		end
	end
	page:Hide()
	return page
end

local function BuildHubFrame()
	if hubFrame then return hubFrame end

	local W, H = 424, 422
	local f = CreateFrame("Frame", "PathfinderHubFrame", UIParent)
	f:SetSize(W, H)
	f:SetPoint("CENTER", UIParent, "CENTER", 0, 36)
	f:SetFrameStrata("HIGH")
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	f:SetScript("OnShow", function(self)
		self:Raise()
		PH:RefreshActiveTab()
	end)
	ApplyHUDShell(f)
	tinsert(UISpecialFrames, "PathfinderHubFrame")

	-- Header
	local title = f:CreateFontString(nil, "OVERLAY")
	SetHUDFont(title, 13.5)
	title:SetPoint("TOPLEFT", 12, -8)
	title:SetTextColor(0.96, 0.97, 0.99)
	title:SetText("Pathfinder")

	local sub = f:CreateFontString(nil, "OVERLAY")
	SetHUDFont(sub, 10)
	sub:SetPoint("LEFT", title, "RIGHT", 7, -1)
	sub:SetTextColor(0.48, 0.52, 0.60)
	sub:SetText("Quests · Arrow · Map · Ores")

	local closeBtn = CreateFrame("Button", nil, f)
	closeBtn:SetSize(20, 20)
	closeBtn:SetPoint("TOPRIGHT", -6, -5)
	local cBg = closeBtn:CreateTexture(nil, "BACKGROUND")
	cBg:SetAllPoints(closeBtn)
	cBg:SetTexture(WHITE_TEX)
	cBg:SetVertexColor(0.85, 0.22, 0.24, 0)
	local cFS = closeBtn:CreateFontString(nil, "OVERLAY")
	SetHUDFont(cFS, 13)
	cFS:SetPoint("CENTER", 0, 0)
	cFS:SetText("×")
	cFS:SetTextColor(0.58, 0.62, 0.70)
	closeBtn:SetScript("OnEnter", function() cBg:SetVertexColor(0.85, 0.22, 0.24, 0.24); cFS:SetTextColor(1, 0.55, 0.55) end)
	closeBtn:SetScript("OnLeave", function() cBg:SetVertexColor(0.85, 0.22, 0.24, 0); cFS:SetTextColor(0.58, 0.62, 0.70) end)
	closeBtn:SetScript("OnClick", function() f:Hide() end)

	local hSep = f:CreateTexture(nil, "ARTWORK")
	hSep:SetHeight(1)
	hSep:SetPoint("TOPLEFT", 0, -29)
	hSep:SetPoint("TOPRIGHT", 0, -29)
	hSep:SetTexture(WHITE_TEX)
	hSep:SetVertexColor(1, 1, 1, 0.06)

	-- 4 Unified Segmented Tabs
	local tabDefs = {
		{ key = "quests", lbl = "Quests" },
		{ key = "arrow",  lbl = "Arrow" },
		{ key = "map",    lbl = "Map" },
		{ key = "ores",   lbl = "Ores" },
	}
	f.tabBtns = {}
	local tabW = 97
	for i = 1, #tabDefs do
		local td = tabDefs[i]
		local tb = MakeGhostBtn(f, tabW, 22, td.lbl, function()
			activeTab = td.key
			PH:RefreshActiveTab()
		end)
		tb:SetPoint("TOPLEFT", 12 + (i - 1) * (tabW + 4), -36)
		f.tabBtns[td.key] = tb
	end

	local tSep = f:CreateTexture(nil, "ARTWORK")
	tSep:SetHeight(1)
	tSep:SetPoint("TOPLEFT", 12, -62)
	tSep:SetPoint("TOPRIGHT", -12, -62)
	tSep:SetTexture(WHITE_TEX)
	tSep:SetVertexColor(1, 1, 1, 0.06)

	local fSep = f:CreateTexture(nil, "ARTWORK")
	fSep:SetHeight(1)
	fSep:SetPoint("BOTTOMLEFT", 0, 38)
	fSep:SetPoint("BOTTOMRIGHT", 0, 38)
	fSep:SetTexture(WHITE_TEX)
	fSep:SetVertexColor(1, 1, 1, 0.06)

	f.pages = {
		quests = BuildQuestsPage(f),
		arrow  = BuildArrowPage(f),
		map    = BuildMapPage(f),
		ores   = BuildOresPage(f),
	}

	f:Hide()
	hubFrame = f
	return f
end

function PH:Open(tab)
	if tab and (tab == "quests" or tab == "arrow" or tab == "map" or tab == "ores") then
		activeTab = tab
	end
	local f = BuildHubFrame()
	f:Show()
	self:RefreshActiveTab()
end

function PH:Toggle(tab)
	local f = BuildHubFrame()
	if f:IsShown() and (not tab or tab == activeTab) then
		f:Hide()
	else
		self:Open(tab)
	end
end

-- NerdsDock Pill (Auto-docks into NerdsDock!) -----------------------

local function ShowPillTooltip(owner)
	GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
	local r, g, b = GetClassRGB()
	GameTooltip:SetText("Pathfinder", r, g, b)

	local qOn = Questie and Questie.db and Questie.db.profile and Questie.db.profile.enabled
	local aOn = TomGet("arrow", "enable", true)
	local mOn = LeaGet("RevealMaps")
	local oCfg = PathfinderOreVeins and PathfinderOreVeins.GetConfig and PathfinderOreVeins.GetConfig()
	local oOn = oCfg and oCfg.enabled

	GameTooltip:AddDoubleLine("Quests (Questie):", qOn and "|cff4ade80ON|r" or "|cff9ca3afOFF|r", 0.68, 0.72, 0.78, 1, 1, 1)
	GameTooltip:AddDoubleLine("Arrow (TomTom):", aOn and "|cff4ade80ON|r" or "|cff9ca3afOFF|r", 0.68, 0.72, 0.78, 1, 1, 1)
	GameTooltip:AddDoubleLine("Map Reveal (Leatrix):", mOn and "|cff4ade80ON|r" or "|cff9ca3afOFF|r", 0.68, 0.72, 0.78, 1, 1, 1)
	if oOn and PathfinderOreVeins and PathfinderOreVeins.GetActiveFilterSummary then
		GameTooltip:AddDoubleLine("Ore Veins:", "|cfffacc15" .. PathfinderOreVeins.GetActiveFilterSummary(oCfg) .. "|r", 0.68, 0.72, 0.78, 1, 1, 1)
	else
		GameTooltip:AddDoubleLine("Ore Veins:", "|cff9ca3afOFF|r", 0.68, 0.72, 0.78, 1, 1, 1)
	end
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine("|cff9ca3afLeft-Click:|r Unified Settings Hub", 1, 1, 1)
	GameTooltip:AddLine("|cff9ca3afRight-Click:|r Toggle Ore Veins", 1, 1, 1)
	if owner._ndFloatPod or not owner._ndDocked then
		GameTooltip:AddLine("|cff9ca3afDrag:|r Move anywhere", 1, 1, 1)
	end
	GameTooltip:Show()
end

function PH:RefreshPill()
	if not pillFrame then return end
	local oCfg = PathfinderOreVeins and PathfinderOreVeins.GetConfig and PathfinderOreVeins.GetConfig()
	if oCfg and oCfg.enabled then
		pillFrame.fs:SetText("|cfffacc15Ores|r")
	else
		pillFrame.fs:SetText("|cffcbd5e1PF|r")
	end
end

local function CreatePill()
	if pillFrame then return pillFrame end
	local f = CreateFrame("Button", "PathfinderPill", UIParent)
	f:SetSize(56, 20)
	f:SetPoint("TOP", UIParent, "TOP", -210, -14)
	f:SetFrameStrata("MEDIUM")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	f:RegisterForDrag("LeftButton")
	f:SetBackdrop(BACKDROP_SHELL)
	f:SetBackdropColor(0.05, 0.05, 0.07, 0.92)
	f:SetBackdropBorderColor(0.14, 0.15, 0.19, 1)

	local fs = f:CreateFontString(nil, "OVERLAY")
	SetHUDFont(fs, 11)
	fs:SetPoint("CENTER", 0, 0)
	fs:SetText("|cffcbd5e1PF|r")
	f.fs = fs

	f:SetScript("OnDragStart", function(self)
		if not self._ndDocked then
			self._drag = true
			self:StartMoving()
		end
	end)
	f:SetScript("OnDragStop", function(self)
		if self._drag then
			self:StopMovingOrSizing()
			self._drag = false
		end
	end)
	f:SetScript("OnClick", function(self, btn)
		if self._drag then return end
		if btn == "RightButton" then
			local c = PathfinderOreVeins and PathfinderOreVeins.GetConfig and PathfinderOreVeins.GetConfig()
			if c then
				c.enabled = not c.enabled
				PathfinderOreVeins:RefreshAll(true)
				PH:RefreshPill()
				if hubFrame and hubFrame:IsShown() then PH:RefreshActiveTab() end
				if GameTooltip:IsOwned(self) then ShowPillTooltip(self) end
			end
		else
			PH:Toggle()
		end
	end)
	f:SetScript("OnEnter", function(self)
		self:SetBackdropBorderColor(0.32, 0.36, 0.44, 1)
		ShowPillTooltip(self)
	end)
	f:SetScript("OnLeave", function(self)
		self:SetBackdropBorderColor(0.14, 0.15, 0.19, 1)
		GameTooltip:Hide()
	end)

	pillFrame = f
	return f
end

local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function(self)
	self:UnregisterEvent("PLAYER_LOGIN")
	CreatePill()
	PH:RefreshPill()
	if _G.NerdsDock and _G.NerdsDock.ScanAndDock then
		_G.NerdsDock:ScanAndDock()
	end
end)
