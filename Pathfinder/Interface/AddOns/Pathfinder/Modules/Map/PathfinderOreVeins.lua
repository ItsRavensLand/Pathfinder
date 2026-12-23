----------------------------------------------------------------------
-- Pathfinder Ore Veins (GatherMate-style Mining Node Overlay)
-- Zero extra DB memory: reads all Classic/TBC/WotLK mining nodes
-- directly from Pathfinder's existing QuestieDB object spawn tables.
-- Renders ONLY the active World Map zone and current Minimap zone
-- using pooled frames (zero frame leaks, zero combat taint).
----------------------------------------------------------------------

local QuestieDB = QuestieLoader:ImportModule("QuestieDB")
local ZoneDB    = QuestieLoader:ImportModule("ZoneDB")

local PathfinderOreVeins = {}
_G.PathfinderOreVeins = PathfinderOreVeins

local floor, format, lower = math.floor, string.format, string.lower
local tinsert, tremove, tconcat = table.insert, table.remove, table.concat

local HBD_REF_WORLD   = "PathfinderOreWorld"
local HBD_REF_MINIMAP = "PathfinderOreMinimap"
local PICKAXE_ICON    = "Interface\\Icons\\Trade_Mining"

-- Mining nodes ordered from lowest to highest priority (higher priority icon wins on shared spawn points)
local ORE_NODES = {
	-- Classic
	{ id = 1731,   itemId = 2770,  name = "Copper Vein",              tier = "classic", key = "copper",     skill = 1,   prio = 10, icon = "Interface\\Icons\\INV_Ore_Copper_01" },
	{ id = 1732,   itemId = 2771,  name = "Tin Vein",                 tier = "classic", key = "tin",        skill = 65,  prio = 20, icon = "Interface\\Icons\\INV_Ore_Tin_01" },
	{ id = 1733,   itemId = 2775,  name = "Silver Vein",              tier = "classic", key = "silver",     skill = 75,  prio = 25, icon = "Interface\\Icons\\INV_Stone_16" },
	{ id = 1735,   itemId = 2772,  name = "Iron Deposit",             tier = "classic", key = "iron",       skill = 125, prio = 30, icon = "Interface\\Icons\\INV_Ore_Iron_01" },
	{ id = 1734,   itemId = 2776,  name = "Gold Vein",                tier = "classic", key = "gold",       skill = 155, prio = 35, icon = "Interface\\Icons\\INV_Ore_Copper_01" },
	{ id = 2040,   itemId = 3858,  name = "Mithril Deposit",          tier = "classic", key = "mithril",    skill = 175, prio = 40, icon = "Interface\\Icons\\INV_Ore_Mithril_02" },
	{ id = 123310, itemId = 3858,  name = "Ooze Covered Mithril",     tier = "classic", key = "mithril",    skill = 175, prio = 41, icon = "Interface\\Icons\\INV_Ore_Mithril_02" },
	{ id = 2047,   itemId = 7911,  name = "Truesilver Deposit",       tier = "classic", key = "truesilver", skill = 230, prio = 45, icon = "Interface\\Icons\\INV_Ore_TrueSilver_01" },
	{ id = 324,    itemId = 10620, name = "Small Thorium Vein",       tier = "classic", key = "thorium",    skill = 245, prio = 50, icon = "Interface\\Icons\\INV_Ore_Thorium_02" },
	{ id = 175404, itemId = 10620, name = "Rich Thorium Vein",        tier = "classic", key = "thorium",    skill = 275, prio = 55, icon = "Interface\\Icons\\INV_Ore_Thorium_02" },

	-- TBC (Outland)
	{ id = 181555, itemId = 23424, name = "Fel Iron Deposit",         tier = "tbc",     key = "feliron",    skill = 300, prio = 60, icon = "Interface\\Icons\\INV_Ore_FelIron" },
	{ id = 181556, itemId = 23425, name = "Adamantite Deposit",       tier = "tbc",     key = "adamantite", skill = 325, prio = 65, icon = "Interface\\Icons\\INV_Ore_Adamantium" },
	{ id = 181569, itemId = 23425, name = "Rich Adamantite Deposit",  tier = "tbc",     key = "adamantite", skill = 350, prio = 70, icon = "Interface\\Icons\\INV_Ore_Adamantium" },
	{ id = 181570, itemId = 23425, name = "Rich Adamantite Deposit",  tier = "tbc",     key = "adamantite", skill = 350, prio = 70, icon = "Interface\\Icons\\INV_Ore_Adamantium" },
	{ id = 181557, itemId = 23426, name = "Khorium Vein",             tier = "tbc",     key = "khorium",    skill = 375, prio = 75, icon = "Interface\\Icons\\INV_Ore_Khorium" },

	-- WotLK (Northrend)
	{ id = 189978, itemId = 36909, name = "Cobalt Deposit",           tier = "wotlk",   key = "cobalt",     skill = 350, prio = 80, icon = "Interface\\Icons\\INV_Ore_Cobalt" },
	{ id = 189979, itemId = 36909, name = "Rich Cobalt Deposit",      tier = "wotlk",   key = "cobalt",     skill = 375, prio = 85, icon = "Interface\\Icons\\INV_Ore_Cobalt" },
	{ id = 189980, itemId = 36912, name = "Saronite Deposit",         tier = "wotlk",   key = "saronite",   skill = 400, prio = 90, icon = "Interface\\Icons\\INV_Ore_Saronite_01" },
	{ id = 189981, itemId = 36912, name = "Rich Saronite Deposit",    tier = "wotlk",   key = "saronite",   skill = 425, prio = 95, icon = "Interface\\Icons\\INV_Ore_Saronite_01" },
	{ id = 191133, itemId = 36910, name = "Titanium Vein",            tier = "wotlk",   key = "titanium",   skill = 450, prio = 100, icon = "Interface\\Icons\\INV_Ore_Platinum_01" },
}

local function ResolveOreIcon(def)
	if def.resolvedIcon then return def.resolvedIcon end
	local tex = def.itemId and GetItemIcon and GetItemIcon(def.itemId)
	if tex and tex ~= "" then
		def.resolvedIcon = tex
		return tex
	end
	def.resolvedIcon = def.icon or PICKAXE_ICON
	return def.resolvedIcon
end

local FILTER_CYCLE = { "all", "wotlk", "titanium", "saronite", "cobalt", "tbc", "classic" }
local FILTER_LABELS = {
	all        = "All Ores",
	wotlk      = "WotLK (Cobalt/Saronite/Titanium)",
	tbc        = "TBC (Fel Iron/Adamantite/Khorium)",
	classic    = "Classic (Copper - Thorium)",
	titanium   = "Titanium Only",
	saronite   = "Saronite Only",
	cobalt     = "Cobalt Only",
	khorium    = "Khorium Only",
	adamantite = "Adamantite Only",
	feliron    = "Fel Iron Only",
	thorium    = "Thorium Only",
	mithril    = "Mithril Only",
	truesilver = "Truesilver Only",
	gold       = "Gold Only",
	iron       = "Iron Only",
	silver     = "Silver Only",
	tin        = "Tin Only",
	copper     = "Copper Only",
}

-- Cached index: zoneNodesByUiMap[uiMapID] = list of { x, y, nodes = { oreDef, ... } }
-- Built lazily only the first time Ore Veins are enabled.
local indexBuilt = false
local zoneRawSpawns = {} -- [uiMapID] = { { x = 0..100, y = 0..100, def = oreDef }, ... }

local worldPool, activeWorld = {}, {}
local miniPool,  activeMini  = {}, {}
local lastWorldUiMapID = nil
local lastMiniUiMapID  = nil
local mapToggleBtn     = nil

-- Settings Helper ---------------------------------------------------

local function GetConfig()
	if not (Questie and Questie.db and Questie.db.profile) then
		return nil
	end
	local cfg = Questie.db.profile.pfOreVeins
	if type(cfg) ~= "table" then
		cfg = {
			enabled = false,
			minimap = true,
			filter  = "all",
		}
		Questie.db.profile.pfOreVeins = cfg
	end
	if cfg.minimap == nil then cfg.minimap = true end
	if not cfg.filter or cfg.filter == "" then cfg.filter = "all" end
	return cfg
end

local function NodeMatchesFilter(def, filter)
	if not filter or filter == "all" then return true end
	if def.tier == filter or def.key == filter then return true end
	return false
end

-- Lazy Spawn Index Builder (0 extra DB memory) ----------------------

local function EnsureIndexBuilt()
	if indexBuilt then return true end
	if not (QuestieDB and QuestieDB.GetObject and ZoneDB and ZoneDB.GetUiMapIdByAreaId) then
		return false
	end
	if not Questie or not Questie.started then
		return false
	end

	for _, def in ipairs(ORE_NODES) do
		local obj = QuestieDB:GetObject(def.id)
		if obj and obj.spawns then
			for areaID, coords in pairs(obj.spawns) do
				local uiMapID = ZoneDB:GetUiMapIdByAreaId(areaID)
				if uiMapID and uiMapID > 0 and type(coords) == "table" then
					local bucket = zoneRawSpawns[uiMapID]
					if not bucket then
						bucket = {}
						zoneRawSpawns[uiMapID] = bucket
					end
					for i = 1, #coords do
						local c = coords[i]
						if c and c[1] and c[2] and c[1] > 0 and c[2] > 0 then
							bucket[#bucket + 1] = { x = c[1], y = c[2], def = def }
						end
					end
				end
			end
		end
	end

	indexBuilt = true
	return true
end

-- Merge overlapping spawns in a single zone for the active filter
local function BuildFilteredZoneClusters(uiMapID, filter)
	local raw = zoneRawSpawns[uiMapID]
	if not raw or #raw == 0 then return nil end

	local clusters = {}
	local byCoord = {}

	for i = 1, #raw do
		local entry = raw[i]
		local def = entry.def
		if NodeMatchesFilter(def, filter) then
			-- Snap to 0.3% grid so shared spawn points (e.g. Titanium + Rich Saronite) merge cleanly
			local gx = floor(entry.x * 3 + 0.5)
			local gy = floor(entry.y * 3 + 0.5)
			local key = gx * 1000 + gy
			local cl = byCoord[key]
			if not cl then
				cl = {
					x = entry.x,
					y = entry.y,
					best = def,
					names = { [def.name] = def.skill },
					nameList = { def.name },
				}
				byCoord[key] = cl
				clusters[#clusters + 1] = cl
			else
				if def.prio > cl.best.prio then
					cl.best = def
				end
				if not cl.names[def.name] then
					cl.names[def.name] = def.skill
					cl.nameList[#cl.nameList + 1] = def.name
				end
			end
		end
	end

	return clusters
end

-- Pin Frame Pools ---------------------------------------------------

local function OnPinEnter(self)
	local tip = (not self.isMinimap and WorldMapFrame and WorldMapFrame:IsVisible()) and WorldMapTooltip or GameTooltip
	if not tip then return end
	if not self.isMinimap and WorldMapPOIFrame then
		WorldMapPOIFrame.allowBlobTooltip = false
	end
	tip:SetOwner(self, "ANCHOR_RIGHT")
	tip:ClearLines()
	local cl = self.cluster
	if cl then
		tip:AddLine(cl.best.name, 1, 0.85, 0.2)
		if #cl.nameList > 1 then
			for i = 1, #cl.nameList do
				local n = cl.nameList[i]
				if n ~= cl.best.name then
					tip:AddLine("Also spawns: " .. n, 0.80, 0.86, 0.92)
				end
			end
		end
		tip:AddLine(format("Mining Skill: %d+   (%.1f, %.1f)", cl.best.skill, cl.x, cl.y), 0.72, 0.88, 1.0)
		if not self.isMinimap and TomTom and TomTom.AddZWaypoint then
			tip:AddLine("Left-Click: Set TomTom waypoint", 0.30, 1.0, 0.50)
		end
	end
	tip:Show()
end

local function OnPinLeave(self)
	if not self.isMinimap and WorldMapPOIFrame then
		WorldMapPOIFrame.allowBlobTooltip = true
	end
	if WorldMapTooltip and WorldMapTooltip:GetOwner() == self then
		WorldMapTooltip:Hide()
	end
	if GameTooltip and GameTooltip:GetOwner() == self then
		GameTooltip:Hide()
	end
end

local function OnWorldPinClick(self, button)
	if button == "RightButton" then
		if WorldMapZoomOutButton_OnClick then
			WorldMapZoomOutButton_OnClick()
		end
		return
	end
	if button == "LeftButton" and self.cluster and self.uiMapID then
		if QuestieCompat and QuestieCompat.TomTom_AddWaypoint then
			if TomTom and TomTom.RemoveWaypoint and Questie and Questie.db and Questie.db.char then
				if Questie.db.char._pathfinder_tmp_waypoint then
					TomTom:RemoveWaypoint(Questie.db.char._pathfinder_tmp_waypoint)
					Questie.db.char._pathfinder_tmp_waypoint = nil
				end
			end
			local uid = QuestieCompat.TomTom_AddWaypoint(self.cluster.best.name, self.uiMapID, self.cluster.x, self.cluster.y)
			if uid and Questie and Questie.db and Questie.db.char then
				Questie.db.char._pathfinder_tmp_waypoint = uid
			end
		end
	end
end

local function AcquirePin(isMinimap)
	local pool = isMinimap and miniPool or worldPool
	local pin = tremove(pool)
	if not pin then
		pin = CreateFrame("Button", nil, isMinimap and Minimap or WorldMapButton)
		pin:SetSize(isMinimap and 11 or 13, isMinimap and 11 or 13)
		pin:EnableMouse(true)
		pin.isMinimap = isMinimap
		if not isMinimap then
			pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")
			pin:SetScript("OnClick", OnWorldPinClick)
		end
		pin:SetScript("OnEnter", OnPinEnter)
		pin:SetScript("OnLeave", OnPinLeave)

		local bg = pin:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints(pin)
		bg:SetTexture("Interface\\Buttons\\WHITE8X8")
		bg:SetVertexColor(0, 0, 0, 0.85)
		pin.bg = bg

		local tex = pin:CreateTexture(nil, "ARTWORK")
		tex:SetPoint("TOPLEFT", pin, "TOPLEFT", 1, -1)
		tex:SetPoint("BOTTOMRIGHT", pin, "BOTTOMRIGHT", -1, 1)
		tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		pin.tex = tex
	end
	return pin
end

local function ReleaseWorldPins()
	local HBDPins = QuestieCompat and QuestieCompat.HBDPins
	if HBDPins then
		HBDPins:RemoveAllWorldMapIcons(HBD_REF_WORLD)
	end
	for i = #activeWorld, 1, -1 do
		local pin = activeWorld[i]
		activeWorld[i] = nil
		pin.cluster = nil
		pin.uiMapID = nil
		pin:Hide()
		worldPool[#worldPool + 1] = pin
	end
	lastWorldUiMapID = nil
end

local function ReleaseMinimapPins()
	local HBDPins = QuestieCompat and QuestieCompat.HBDPins
	if HBDPins then
		HBDPins:RemoveAllMinimapIcons(HBD_REF_MINIMAP)
	end
	for i = #activeMini, 1, -1 do
		local pin = activeMini[i]
		activeMini[i] = nil
		pin.cluster = nil
		pin.uiMapID = nil
		pin:Hide()
		miniPool[#miniPool + 1] = pin
	end
	lastMiniUiMapID = nil
end

-- Rendering ---------------------------------------------------------

function PathfinderOreVeins:RefreshWorldMap(force)
	local cfg = GetConfig()
	if not cfg or not cfg.enabled then
		ReleaseWorldPins()
		return
	end
	if not WorldMapFrame or not WorldMapFrame:IsShown() then
		return
	end
	if not EnsureIndexBuilt() then return end

	local uiMapID = QuestieCompat and QuestieCompat.GetCurrentUiMapID and QuestieCompat.GetCurrentUiMapID()
	if not uiMapID or uiMapID <= 0 then
		ReleaseWorldPins()
		return
	end
	if not force and lastWorldUiMapID == uiMapID then
		return
	end

	ReleaseWorldPins()
	lastWorldUiMapID = uiMapID

	local clusters = BuildFilteredZoneClusters(uiMapID, cfg.filter)
	if not clusters or #clusters == 0 then return end

	local HBDPins = QuestieCompat and QuestieCompat.HBDPins
	if not HBDPins then return end

	for i = 1, #clusters do
		local cl = clusters[i]
		local pin = AcquirePin(false)
		pin.cluster = cl
		pin.uiMapID = uiMapID
		pin.tex:SetTexture(ResolveOreIcon(cl.best))
		pin:SetSize(13, 13)
		activeWorld[#activeWorld + 1] = pin
		HBDPins:AddWorldMapIconMap(HBD_REF_WORLD, pin, uiMapID, cl.x / 100, cl.y / 100, 1)
	end
	if HBDPins.RescaleWorldMapPins then
		HBDPins.RescaleWorldMapPins()
	end
end

function PathfinderOreVeins:RefreshMinimap(force)
	local cfg = GetConfig()
	if not cfg or not cfg.enabled or not cfg.minimap or IsInInstance() then
		ReleaseMinimapPins()
		return
	end
	if not EnsureIndexBuilt() then return end

	local uiMapID = nil
	if QuestieCompat and QuestieCompat.GetCurrentPlayerPosition then
		local m = QuestieCompat.GetCurrentPlayerPosition()
		uiMapID = m
	end
	if not uiMapID or uiMapID <= 0 then
		ReleaseMinimapPins()
		return
	end
	if not force and lastMiniUiMapID == uiMapID then
		return
	end

	ReleaseMinimapPins()
	lastMiniUiMapID = uiMapID

	local clusters = BuildFilteredZoneClusters(uiMapID, cfg.filter)
	if not clusters or #clusters == 0 then return end

	local HBDPins = QuestieCompat and QuestieCompat.HBDPins
	if not HBDPins then return end

	for i = 1, #clusters do
		local cl = clusters[i]
		local pin = AcquirePin(true)
		pin.cluster = cl
		pin.uiMapID = uiMapID
		pin.tex:SetTexture(ResolveOreIcon(cl.best))
		pin:SetSize(11, 11)
		activeMini[#activeMini + 1] = pin
		HBDPins:AddMinimapIconMap(HBD_REF_MINIMAP, pin, uiMapID, cl.x / 100, cl.y / 100, false, false)
	end
end

function PathfinderOreVeins:RefreshAll(force)
	self:UpdateMapButton()
	self:RefreshWorldMap(force)
	self:RefreshMinimap(force)
end

-- WorldMap Corner Toggle Button -------------------------------------

function PathfinderOreVeins:UpdateMapButton()
	if not mapToggleBtn then return end
	local cfg = GetConfig()
	local on = cfg and cfg.enabled
	if on then
		mapToggleBtn:SetBackdropBorderColor(1.0, 0.82, 0.20, 1)
		mapToggleBtn:SetBackdropColor(0.20, 0.16, 0.06, 0.95)
		mapToggleBtn.icon:SetDesaturated(false)
		mapToggleBtn.icon:SetAlpha(1.0)
	else
		mapToggleBtn:SetBackdropBorderColor(0.32, 0.35, 0.40, 0.9)
		mapToggleBtn:SetBackdropColor(0.08, 0.09, 0.11, 0.88)
		mapToggleBtn.icon:SetDesaturated(true)
		mapToggleBtn.icon:SetAlpha(0.65)
	end
end

local function PositionMapToggleButton()
	if not mapToggleBtn or not WorldMapScrollFrame then return end
	mapToggleBtn:SetParent(WorldMapScrollFrame)
	mapToggleBtn:ClearAllPoints()
	mapToggleBtn:SetPoint("BOTTOMRIGHT", WorldMapScrollFrame, "BOTTOMRIGHT", -6, 6)
	mapToggleBtn:SetFrameStrata("FULLSCREEN_DIALOG")
	mapToggleBtn:SetFrameLevel((WorldMapScrollFrame:GetFrameLevel() or 10) + 100)
end

local function CreateMapToggleButton()
	if mapToggleBtn or not WorldMapScrollFrame then return end

	local btn = CreateFrame("Button", "PathfinderOreToggleButton", WorldMapScrollFrame)
	btn:SetSize(26, 26)
	btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	btn:SetBackdrop({
		bgFile = "Interface\\Buttons\\WHITE8X8",
		edgeFile = "Interface\\Buttons\\WHITE8X8",
		tile = false,
		edgeSize = 1,
		insets = { left = 0, right = 0, top = 0, bottom = 0 },
	})

	local icon = btn:CreateTexture(nil, "ARTWORK")
	icon:SetPoint("TOPLEFT", btn, "TOPLEFT", 2, -2)
	icon:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -2, 2)
	icon:SetTexture(PICKAXE_ICON)
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	btn.icon = icon

	btn:SetScript("OnClick", function(_, mouseBtn)
		local cfg = GetConfig()
		if not cfg then return end
		if mouseBtn == "RightButton" then
			local idx = 1
			for i = 1, #FILTER_CYCLE do
				if FILTER_CYCLE[i] == cfg.filter then
					idx = i
					break
				end
			end
			cfg.filter = FILTER_CYCLE[(idx % #FILTER_CYCLE) + 1]
			cfg.enabled = true
			print("|cff00ff00[Pathfinder Ore]|r Filter: |cffffd100" .. (FILTER_LABELS[cfg.filter] or cfg.filter) .. "|r")
		else
			cfg.enabled = not cfg.enabled
			print("|cff00ff00[Pathfinder Ore]|r Ore Veins: " .. (cfg.enabled and "|cff33ff66ON|r" or "|cffff5555OFF|r"))
		end
		PathfinderOreVeins:RefreshAll(true)
		if GameTooltip:GetOwner() == btn then
			btn:GetScript("OnEnter")(btn)
		end
	end)

	btn:SetScript("OnEnter", function(self)
		local cfg = GetConfig()
		GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
		GameTooltip:SetText("Pathfinder Ore Veins", 1, 0.85, 0.2)
		if cfg then
			GameTooltip:AddLine("Status: " .. (cfg.enabled and "|cff33ff66ON|r" or "|cffff5555OFF|r"), 1, 1, 1)
			GameTooltip:AddLine("Filter: |cffffd100" .. (FILTER_LABELS[cfg.filter] or cfg.filter) .. "|r", 0.85, 0.9, 1)
			GameTooltip:AddLine("Minimap: " .. (cfg.minimap and "|cff33ff66ON|r" or "|cffff5555OFF|r"), 0.85, 0.9, 1)
		end
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("Left-Click: Toggle Ore Veins ON/OFF", 0.4, 1, 0.5)
		GameTooltip:AddLine("Right-Click: Cycle Ore Filter", 0.4, 0.85, 1)
		GameTooltip:AddLine("Commands: /pf ore [all|wotlk|titanium|saronite|cobalt|minimap]", 0.65, 0.72, 0.80)
		GameTooltip:Show()
	end)
	btn:SetScript("OnLeave", GameTooltip_Hide)

	mapToggleBtn = btn
	PositionMapToggleButton()
	PathfinderOreVeins:UpdateMapButton()
end

-- Slash Handler (/pf ore ...) ---------------------------------------

function PathfinderOreVeins:HandleSlash(arg)
	local cfg = GetConfig()
	if not cfg then
		print("|cff00ff00[Pathfinder Ore]|r Database is still loading, try again in a moment.")
		return
	end

	arg = lower(string.trim(arg or ""))
	if arg == "" then
		cfg.enabled = not cfg.enabled
		print("|cff00ff00[Pathfinder Ore]|r Ore Veins: " .. (cfg.enabled and "|cff33ff66ON|r" or "|cffff5555OFF|r") .. " (Filter: " .. (FILTER_LABELS[cfg.filter] or cfg.filter) .. ")")
	elseif arg == "on" then
		cfg.enabled = true
		print("|cff00ff00[Pathfinder Ore]|r Ore Veins: |cff33ff66ON|r")
	elseif arg == "off" then
		cfg.enabled = false
		print("|cff00ff00[Pathfinder Ore]|r Ore Veins: |cffff5555OFF|r")
	elseif arg == "minimap" or arg == "mini" then
		cfg.minimap = not cfg.minimap
		print("|cff00ff00[Pathfinder Ore]|r Minimap Ore Veins: " .. (cfg.minimap and "|cff33ff66ON|r" or "|cffff5555OFF|r"))
	elseif FILTER_LABELS[arg] then
		cfg.filter = arg
		cfg.enabled = true
		print("|cff00ff00[Pathfinder Ore]|r Filter set to: |cffffd100" .. FILTER_LABELS[arg] .. "|r")
	else
		print("|cff00ff00[Pathfinder Ore]|r Usage:")
		print("  |cffffff00/pf ore|r — Toggle Ore Veins ON/OFF")
		print("  |cffffff00/pf ore minimap|r — Toggle Minimap pins ON/OFF")
		print("  |cffffff00/pf ore all|wotlk|tbc|classic|r — Filter by expansion")
		print("  |cffffff00/pf ore titanium|saronite|cobalt|thorium|mithril|adamantite|feliron|r — Specific ore")
		return
	end

	self:RefreshAll(true)
end

-- Event Driver ------------------------------------------------------

local evFrame = CreateFrame("Frame")
evFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
evFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
evFrame:RegisterEvent("WORLD_MAP_UPDATE")

local initPoll = 0
evFrame:SetScript("OnEvent", function(self, event)
	if event == "WORLD_MAP_UPDATE" then
		if WorldMapFrame and WorldMapFrame:IsShown() then
			CreateMapToggleButton()
			PathfinderOreVeins:RefreshWorldMap(false)
		end
	elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
		CreateMapToggleButton()
		if Questie and Questie.started then
			PathfinderOreVeins:RefreshAll(true)
		else
			-- Wait cleanly until Questie finishes async startup, then stop OnUpdate
			initPoll = 0
			self:SetScript("OnUpdate", function(f, elapsed)
				initPoll = initPoll + elapsed
				if initPoll < 0.5 then return end
				initPoll = 0
				if Questie and Questie.started then
					f:SetScript("OnUpdate", nil)
					CreateMapToggleButton()
					PathfinderOreVeins:RefreshAll(true)
				end
			end)
		end
	end
end)

if WorldMapFrame then
	WorldMapFrame:HookScript("OnShow", function()
		CreateMapToggleButton()
		PositionMapToggleButton()
		PathfinderOreVeins:RefreshWorldMap(true)
	end)
end
