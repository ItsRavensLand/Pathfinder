----------------------------------------------------------------------
-- Pathfinder Ore Veins (GatherMate-style Mining Node Overlay)
-- Zero extra DB memory: reads all 46 Classic/TBC/WotLK mining node IDs
-- (21,600+ spawns) directly from Pathfinder's existing QuestieDB.
-- Includes a WorldMap-only Mini Ore Filter Menu with per-ore toggles,
-- expansion presets, live zone counts, and 1-click TomTom waypoints.
----------------------------------------------------------------------

local QuestieDB = QuestieLoader:ImportModule("QuestieDB")
local ZoneDB    = QuestieLoader:ImportModule("ZoneDB")

local PathfinderOreVeins = {}
_G.PathfinderOreVeins = PathfinderOreVeins

local floor, max, min = math.floor, math.max, math.min
local format, lower = string.format, string.lower
local tinsert, tremove = table.insert, table.remove

local HBD_REF_WORLD   = "PathfinderOreWorld"
local HBD_REF_MINIMAP = "PathfinderOreMinimap"
local HBD_SHOW_CURRENT = -1
local PICKAXE_ICON     = "Interface\\AddOns\\Pathfinder\\Icons\\Obsidian\\Townsfolk\\mining.tga"
local SETTINGS_ICON    = "Interface\\AddOns\\Pathfinder\\Icons\\tracker_settings.tga"
local ORE_ICON_DIR     = "Interface\\AddOns\\Pathfinder\\Icons\\Ores\\"
local ORE_RING_ICON    = "Interface\\AddOns\\Pathfinder\\Icons\\ore_ring.tga"
local ORE_HEX_ICON     = "Interface\\AddOns\\Pathfinder\\Icons\\ore_hex.tga"
local ORE_DIAMOND_ICON = "Interface\\AddOns\\Pathfinder\\Icons\\ore_diamond.tga"
local FONT_PATH        = "Fonts\\FRIZQT__.TTF"

-- Hollow minimap shapes by ore tier/rarity (all have a wide 100% transparent center for Blizzard's yellow dot)
local ORE_RING_SHAPES = {
	titanium   = ORE_DIAMOND_ICON,
	khorium    = ORE_DIAMOND_ICON,
	truesilver = ORE_DIAMOND_ICON,
	gold       = ORE_DIAMOND_ICON,
	silver     = ORE_DIAMOND_ICON,
	darkiron   = ORE_DIAMOND_ICON,
	saronite   = ORE_HEX_ICON,
	cobalt     = ORE_HEX_ICON,
	adamantite = ORE_HEX_ICON,
	feliron    = ORE_HEX_ICON,
	nethercite = ORE_HEX_ICON,
	thorium    = ORE_HEX_ICON,
	mithril    = ORE_RING_ICON,
	iron       = ORE_RING_ICON,
	tin        = ORE_RING_ICON,
	copper     = ORE_RING_ICON,
	special    = ORE_RING_ICON,
}

-- Distinct non-yellow ring tints so Blizzard's bright yellow Find Minerals dot always pops inside the hollow center
local ORE_RING_COLORS = {
	titanium   = { 0.94, 0.97, 1.00 }, -- Platinum white
	saronite   = { 0.18, 0.92, 0.72 }, -- Saronite teal
	cobalt     = { 0.32, 0.68, 1.00 }, -- Ice blue
	khorium    = { 0.95, 0.42, 0.98 }, -- Magenta
	adamantite = { 0.62, 0.56, 0.98 }, -- Indigo
	feliron    = { 0.42, 0.96, 0.34 }, -- Fel green
	nethercite = { 0.24, 0.86, 0.98 }, -- Arcane cyan
	thorium    = { 0.26, 0.84, 0.52 }, -- Emerald
	darkiron   = { 0.92, 0.34, 0.34 }, -- Crimson
	truesilver = { 0.80, 0.86, 0.98 }, -- Silver-blue
	mithril    = { 0.58, 0.74, 0.90 }, -- Steel
	gold       = { 1.00, 0.62, 0.18 }, -- Amber-orange
	iron       = { 0.74, 0.66, 0.58 }, -- Warm slate
	silver     = { 0.84, 0.88, 0.92 }, -- Pale silver
	tin        = { 0.72, 0.74, 0.46 }, -- Bronze
	copper     = { 0.96, 0.52, 0.24 }, -- Copper
	special    = { 0.94, 0.50, 0.44 }, -- Coral
}

local BACKDROP_SOLID = {
	bgFile   = "Interface\\Buttons\\WHITE8X8",
	edgeFile = "Interface\\Buttons\\WHITE8X8",
	tile     = false,
	edgeSize = 1,
	insets   = { left = 0, right = 0, top = 0, bottom = 0 },
}

-- Canonical ore categories for the WorldMap Mini Filter Menu (ordered WotLK -> TBC -> Classic)
local ORE_CATEGORIES = {
	-- WotLK (Northrend)
	{ key = "titanium",   label = "Titanium",    tier = "wotlk",   skill = 450, itemId = 36910, icon = "Interface\\Icons\\INV_Ore_Platinum_01" },
	{ key = "saronite",   label = "Saronite",    tier = "wotlk",   skill = 400, itemId = 36912, icon = "Interface\\Icons\\INV_Ore_Saronite_01" },
	{ key = "cobalt",     label = "Cobalt",      tier = "wotlk",   skill = 350, itemId = 36909, icon = "Interface\\Icons\\INV_Ore_Cobalt" },
	-- TBC (Outland)
	{ key = "khorium",    label = "Khorium",     tier = "tbc",     skill = 375, itemId = 23426, icon = "Interface\\Icons\\INV_Ore_Khorium" },
	{ key = "adamantite", label = "Adamantite",  tier = "tbc",     skill = 325, itemId = 23425, icon = "Interface\\Icons\\INV_Ore_Adamantium" },
	{ key = "feliron",    label = "Fel Iron",    tier = "tbc",     skill = 300, itemId = 23424, icon = "Interface\\Icons\\INV_Ore_FelIron" },
	{ key = "nethercite", label = "Nethercite",  tier = "tbc",     skill = 350, itemId = 32464, icon = "Interface\\Icons\\INV_Ore_Nethercite" },
	-- Classic (Azeroth)
	{ key = "thorium",    label = "Thorium",     tier = "classic", skill = 245, itemId = 10620, icon = "Interface\\Icons\\INV_Ore_Thorium_02" },
	{ key = "darkiron",   label = "Dark Iron",   tier = "classic", skill = 230, itemId = 11370, icon = "Interface\\Icons\\INV_Ore_Mithril_01" },
	{ key = "truesilver", label = "Truesilver",  tier = "classic", skill = 230, itemId = 7911,  icon = "Interface\\Icons\\INV_Ore_TrueSilver_01" },
	{ key = "mithril",    label = "Mithril",     tier = "classic", skill = 175, itemId = 3858,  icon = "Interface\\Icons\\INV_Ore_Mithril_02" },
	{ key = "gold",       label = "Gold",        tier = "classic", skill = 155, itemId = 2776,  icon = "Interface\\Icons\\INV_Ore_Copper_01" },
	{ key = "iron",       label = "Iron",        tier = "classic", skill = 125, itemId = 2772,  icon = "Interface\\Icons\\INV_Ore_Iron_01" },
	{ key = "silver",     label = "Silver",      tier = "classic", skill = 75,  itemId = 2775,  icon = "Interface\\Icons\\INV_Stone_16" },
	{ key = "tin",        label = "Tin",         tier = "classic", skill = 65,  itemId = 2771,  icon = "Interface\\Icons\\INV_Ore_Tin_01" },
	{ key = "copper",     label = "Copper",      tier = "classic", skill = 1,   itemId = 2770,  icon = "Interface\\Icons\\INV_Ore_Copper_01" },
	{ key = "special",    label = "Quest/Spec.", tier = "classic", skill = 65,  itemId = 3340,  icon = "Interface\\Icons\\INV_Ore_Iron_01" },
}

local CAT_BY_KEY = {}
for _, cat in ipairs(ORE_CATEGORIES) do
	CAT_BY_KEY[cat.key] = cat
end

-- Complete WotLK 3.3.5a mining object ID table (all 46 object IDs incl. zone-specific & Ooze-covered variants)
local ORE_NODES = {
	-- Copper Veins (1731 + zone-specific Barrens 3763, Redridge 2055, Ghostlands 181248, 103713)
	{ id = 1731,   itemId = 2770,  name = "Copper Vein",                     tier = "classic", key = "copper",     skill = 1,   prio = 10, icon = "Interface\\Icons\\INV_Ore_Copper_01" },
	{ id = 3763,   itemId = 2770,  name = "Copper Vein",                     tier = "classic", key = "copper",     skill = 1,   prio = 10, icon = "Interface\\Icons\\INV_Ore_Copper_01" },
	{ id = 2055,   itemId = 2770,  name = "Copper Vein",                     tier = "classic", key = "copper",     skill = 1,   prio = 10, icon = "Interface\\Icons\\INV_Ore_Copper_01" },
	{ id = 181248, itemId = 2770,  name = "Copper Vein",                     tier = "classic", key = "copper",     skill = 1,   prio = 10, icon = "Interface\\Icons\\INV_Ore_Copper_01" },
	{ id = 103713, itemId = 2770,  name = "Copper Vein",                     tier = "classic", key = "copper",     skill = 1,   prio = 10, icon = "Interface\\Icons\\INV_Ore_Copper_01" },

	-- Tin Veins (1732 + Barrens 3764, Redridge 2054, Ghostlands 181249, 103711)
	{ id = 1732,   itemId = 2771,  name = "Tin Vein",                        tier = "classic", key = "tin",        skill = 65,  prio = 20, icon = "Interface\\Icons\\INV_Ore_Tin_01" },
	{ id = 3764,   itemId = 2771,  name = "Tin Vein",                        tier = "classic", key = "tin",        skill = 65,  prio = 20, icon = "Interface\\Icons\\INV_Ore_Tin_01" },
	{ id = 2054,   itemId = 2771,  name = "Tin Vein",                        tier = "classic", key = "tin",        skill = 65,  prio = 20, icon = "Interface\\Icons\\INV_Ore_Tin_01" },
	{ id = 103711, itemId = 2771,  name = "Tin Vein",                        tier = "classic", key = "tin",        skill = 65,  prio = 20, icon = "Interface\\Icons\\INV_Ore_Tin_01" },
	{ id = 181249, itemId = 2771,  name = "Tin Vein",                        tier = "classic", key = "tin",        skill = 65,  prio = 20, icon = "Interface\\Icons\\INV_Ore_Tin_01" },

	-- Silver Veins (1733 + 105569 + Ooze Covered 73940)
	{ id = 1733,   itemId = 2775,  name = "Silver Vein",                     tier = "classic", key = "silver",     skill = 75,  prio = 25, icon = "Interface\\Icons\\INV_Stone_16" },
	{ id = 105569, itemId = 2775,  name = "Silver Vein",                     tier = "classic", key = "silver",     skill = 75,  prio = 25, icon = "Interface\\Icons\\INV_Stone_16" },
	{ id = 73940,  itemId = 2775,  name = "Ooze Covered Silver Vein",        tier = "classic", key = "silver",     skill = 75,  prio = 26, icon = "Interface\\Icons\\INV_Stone_16" },

	-- Iron Deposits
	{ id = 1735,   itemId = 2772,  name = "Iron Deposit",                    tier = "classic", key = "iron",       skill = 125, prio = 30, icon = "Interface\\Icons\\INV_Ore_Iron_01" },

	-- Gold Veins (1734 + Ooze Covered 73941 + 150080)
	{ id = 1734,   itemId = 2776,  name = "Gold Vein",                       tier = "classic", key = "gold",       skill = 155, prio = 35, icon = "Interface\\Icons\\INV_Ore_Copper_01" },
	{ id = 73941,  itemId = 2776,  name = "Ooze Covered Gold Vein",          tier = "classic", key = "gold",       skill = 155, prio = 36, icon = "Interface\\Icons\\INV_Ore_Copper_01" },
	{ id = 150080, itemId = 2776,  name = "Gold Vein",                       tier = "classic", key = "gold",       skill = 155, prio = 35, icon = "Interface\\Icons\\INV_Ore_Copper_01" },

	-- Mithril Deposits (2040 + Ooze Covered 123310 + 176645 + 150079)
	{ id = 2040,   itemId = 3858,  name = "Mithril Deposit",                 tier = "classic", key = "mithril",    skill = 175, prio = 40, icon = "Interface\\Icons\\INV_Ore_Mithril_02" },
	{ id = 123310, itemId = 3858,  name = "Ooze Covered Mithril Deposit",    tier = "classic", key = "mithril",    skill = 175, prio = 41, icon = "Interface\\Icons\\INV_Ore_Mithril_02" },
	{ id = 176645, itemId = 3858,  name = "Mithril Deposit",                 tier = "classic", key = "mithril",    skill = 175, prio = 40, icon = "Interface\\Icons\\INV_Ore_Mithril_02" },
	{ id = 150079, itemId = 3858,  name = "Mithril Deposit",                 tier = "classic", key = "mithril",    skill = 175, prio = 40, icon = "Interface\\Icons\\INV_Ore_Mithril_02" },

	-- Truesilver Deposits (2047 + Ooze Covered 123309 + 181108 + 150081)
	{ id = 2047,   itemId = 7911,  name = "Truesilver Deposit",              tier = "classic", key = "truesilver", skill = 230, prio = 45, icon = "Interface\\Icons\\INV_Ore_TrueSilver_01" },
	{ id = 123309, itemId = 7911,  name = "Ooze Covered Truesilver Deposit", tier = "classic", key = "truesilver", skill = 230, prio = 46, icon = "Interface\\Icons\\INV_Ore_TrueSilver_01" },
	{ id = 181108, itemId = 7911,  name = "Truesilver Deposit",              tier = "classic", key = "truesilver", skill = 230, prio = 45, icon = "Interface\\Icons\\INV_Ore_TrueSilver_01" },
	{ id = 150081, itemId = 7911,  name = "Truesilver Deposit",              tier = "classic", key = "truesilver", skill = 230, prio = 45, icon = "Interface\\Icons\\INV_Ore_TrueSilver_01" },

	-- Dark Iron Deposit (Searing Gorge / Burning Steppes / Badlands)
	{ id = 165658, itemId = 11370, name = "Dark Iron Deposit",               tier = "classic", key = "darkiron",   skill = 230, prio = 48, icon = "Interface\\Icons\\INV_Ore_Mithril_01" },

	-- Thorium Veins (Small 324 + Felwood 176643 + 150082 + Ooze 123848 + Rich 175404 + Silithus Ooze Rich 177388)
	{ id = 324,    itemId = 10620, name = "Small Thorium Vein",              tier = "classic", key = "thorium",    skill = 245, prio = 50, icon = "Interface\\Icons\\INV_Ore_Thorium_02" },
	{ id = 176643, itemId = 10620, name = "Small Thorium Vein",              tier = "classic", key = "thorium",    skill = 245, prio = 50, icon = "Interface\\Icons\\INV_Ore_Thorium_02" },
	{ id = 150082, itemId = 10620, name = "Small Thorium Vein",              tier = "classic", key = "thorium",    skill = 245, prio = 50, icon = "Interface\\Icons\\INV_Ore_Thorium_02" },
	{ id = 123848, itemId = 10620, name = "Ooze Covered Thorium Vein",       tier = "classic", key = "thorium",    skill = 245, prio = 51, icon = "Interface\\Icons\\INV_Ore_Thorium_02" },
	{ id = 175404, itemId = 10620, name = "Rich Thorium Vein",               tier = "classic", key = "thorium",    skill = 275, prio = 55, icon = "Interface\\Icons\\INV_Ore_Thorium_02" },
	{ id = 177388, itemId = 10620, name = "Ooze Covered Rich Thorium Vein",  tier = "classic", key = "thorium",    skill = 275, prio = 56, icon = "Interface\\Icons\\INV_Ore_Thorium_02" },

	-- Special Classic Veins (Incendicite / Lesser Bloodstone)
	{ id = 1610,   itemId = 3340,  name = "Incendicite Mineral Vein",        tier = "classic", key = "special",    skill = 65,  prio = 15, icon = "Interface\\Icons\\INV_Ore_Iron_01" },
	{ id = 1667,   itemId = 3340,  name = "Incendicite Mineral Vein",        tier = "classic", key = "special",    skill = 65,  prio = 15, icon = "Interface\\Icons\\INV_Ore_Iron_01" },
	{ id = 2653,   itemId = 4278,  name = "Lesser Bloodstone Deposit",       tier = "classic", key = "special",    skill = 75,  prio = 16, icon = "Interface\\Icons\\INV_Ore_Copper_01" },

	-- TBC (Outland)
	{ id = 181555, itemId = 23424, name = "Fel Iron Deposit",                tier = "tbc",     key = "feliron",    skill = 300, prio = 60, icon = "Interface\\Icons\\INV_Ore_FelIron" },
	{ id = 181556, itemId = 23425, name = "Adamantite Deposit",              tier = "tbc",     key = "adamantite", skill = 325, prio = 65, icon = "Interface\\Icons\\INV_Ore_Adamantium" },
	{ id = 181569, itemId = 23425, name = "Rich Adamantite Deposit",         tier = "tbc",     key = "adamantite", skill = 350, prio = 70, icon = "Interface\\Icons\\INV_Ore_Adamantium" },
	{ id = 181570, itemId = 23425, name = "Rich Adamantite Deposit",         tier = "tbc",     key = "adamantite", skill = 350, prio = 70, icon = "Interface\\Icons\\INV_Ore_Adamantium" },
	{ id = 181557, itemId = 23426, name = "Khorium Vein",                    tier = "tbc",     key = "khorium",    skill = 375, prio = 75, icon = "Interface\\Icons\\INV_Ore_Khorium" },
	{ id = 185877, itemId = 32464, name = "Nethercite Deposit",              tier = "tbc",     key = "nethercite", skill = 350, prio = 72, icon = "Interface\\Icons\\INV_Ore_Nethercite" },

	-- WotLK (Northrend)
	{ id = 189978, itemId = 36909, name = "Cobalt Deposit",                  tier = "wotlk",   key = "cobalt",     skill = 350, prio = 80, icon = "Interface\\Icons\\INV_Ore_Cobalt" },
	{ id = 189979, itemId = 36909, name = "Rich Cobalt Deposit",             tier = "wotlk",   key = "cobalt",     skill = 375, prio = 85, icon = "Interface\\Icons\\INV_Ore_Cobalt" },
	{ id = 189980, itemId = 36912, name = "Saronite Deposit",                tier = "wotlk",   key = "saronite",   skill = 400, prio = 90, icon = "Interface\\Icons\\INV_Ore_Saronite_01" },
	{ id = 189981, itemId = 36912, name = "Rich Saronite Deposit",           tier = "wotlk",   key = "saronite",   skill = 425, prio = 95, icon = "Interface\\Icons\\INV_Ore_Saronite_01" },
	{ id = 191133, itemId = 36910, name = "Titanium Vein",                   tier = "wotlk",   key = "titanium",   skill = 450, prio = 100, icon = "Interface\\Icons\\INV_Ore_Platinum_01" },
}

local function ResolveOreIcon(def)
	if def.resolvedIcon then return def.resolvedIcon end
	if def.key then
		def.resolvedIcon = ORE_ICON_DIR .. def.key .. ".tga"
		return def.resolvedIcon
	end
	def.resolvedIcon = def.icon or PICKAXE_ICON
	return def.resolvedIcon
end

-- Cached index built lazily on first enable / menu open (0 extra DB memory)
local indexBuilt = false
local zoneRawSpawns = {} -- [uiMapID] = { { x = 0..100, y = 0..100, def = oreDef }, ... }
local zoneCountsByKey = {} -- [uiMapID] = { [key] = uniqueSpawnCount }

local worldPool, activeWorld = {}, {}
local miniPool,  activeMini  = {}, {}
local lastWorldUiMapID  = nil
local lastWorldW        = 0
local lastWorldH        = 0
local lastMiniUiMapID   = nil
local lastMiniPlayerX   = -1
local lastMiniPlayerY   = -1
local cachedMiniClusters = nil
local mapToggleBtn      = nil
local oreMenuFrame      = nil
local lastWorldPinCount = 0
local miniWatchdogAccum = 0

local MINI_RADIUS_SQ    = 144  -- 12% of zone (~350+ yds, covers full minimap without feeding 400 pins to HBD)
local MINI_MOVE_THRESH  = 4.0  -- Re-window minimap pins only after player moves > 2% of zone

-- Settings Helper (Multi-Select Per-Ore Filter) ---------------------

local function ApplyLegacyFilterToSelected(selected, filter)
	for _, cat in ipairs(ORE_CATEGORIES) do
		if not filter or filter == "all" then
			selected[cat.key] = true
		elseif filter == cat.tier or filter == cat.key then
			selected[cat.key] = true
		else
			selected[cat.key] = false
		end
	end
end

local function GetConfig()
	if not (Questie and Questie.db and Questie.db.profile) then
		return nil
	end
	local cfg = Questie.db.profile.pfOreVeins
	if type(cfg) ~= "table" then
		cfg = {
			enabled = false,
			minimap = true,
			zoneOnlyMenu = true,
			selected = {},
		}
		ApplyLegacyFilterToSelected(cfg.selected, "all")
		Questie.db.profile.pfOreVeins = cfg
	end
	if cfg.minimap == nil then cfg.minimap = true end
	if not cfg.miniPresetV2 then
		cfg.miniStyle = "icons" -- Layer 2 translucent v2 icons (Layer 1 Blizzard yellow dot stays 100%)
		cfg.miniAlpha = 0.70    -- 70% opacity by default (adjustable 10%-100% in Ores menu)
		cfg.miniPresetV2 = true
	end
	if not cfg.menuCleanV2 then
		cfg.zoneOnlyMenu = true
		cfg.menuCleanV2 = true
	end
	if cfg.miniStyle == nil then cfg.miniStyle = "icons" end
	if cfg.miniAlpha == nil then cfg.miniAlpha = 0.70 end
	if cfg.zoneOnlyMenu == nil then cfg.zoneOnlyMenu = true end
	if type(cfg.selected) ~= "table" then
		cfg.selected = {}
		ApplyLegacyFilterToSelected(cfg.selected, cfg.filter or "all")
	else
		-- Ensure newly added ore keys default to true if all existing were true
		local allTrue = true
		for _, cat in ipairs(ORE_CATEGORIES) do
			if cfg.selected[cat.key] == false then
				allTrue = false
				break
			end
		end
		for _, cat in ipairs(ORE_CATEGORIES) do
			if cfg.selected[cat.key] == nil then
				cfg.selected[cat.key] = allTrue
			end
		end
	end
	return cfg
end

PathfinderOreVeins.ORE_CATEGORIES = ORE_CATEGORIES
PathfinderOreVeins.GetConfig = GetConfig
PathfinderOreVeins.ResolveOreIcon = ResolveOreIcon
PathfinderOreVeins.GetActiveFilterSummary = GetActiveFilterSummary

local function NodeMatchesConfig(def, cfg)
	if not cfg or not cfg.selected then return true end
	return cfg.selected[def.key] == true
end

local function GetActiveFilterSummary(cfg)
	if not cfg or not cfg.selected then return "All Ores" end
	local count, total, lastLabel = 0, #ORE_CATEGORIES, ""
	for _, cat in ipairs(ORE_CATEGORIES) do
		if cfg.selected[cat.key] then
			count = count + 1
			lastLabel = cat.label
		end
	end
	if count == 0 then return "None" end
	if count == total then return "All Ores" end
	if count == 1 then return lastLabel .. " Only" end
	return format("%d Ores Selected", count)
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

	-- Precompute unique coordinate counts per ore key per zone for the Mini Menu
	for uiMapID, raw in pairs(zoneRawSpawns) do
		local seen = {}
		local counts = {}
		for i = 1, #raw do
			local e = raw[i]
			local k = e.def.key
			local gx = floor(e.x * 10 + 0.5)
			local gy = floor(e.y * 10 + 0.5)
			local ck = k .. ":" .. (gx * 2000 + gy)
			if not seen[ck] then
				seen[ck] = true
				counts[k] = (counts[k] or 0) + 1
			end
		end
		zoneCountsByKey[uiMapID] = counts
	end

	indexBuilt = true
	return true
end

-- Merge ONLY identical/exact shared spawn coordinates (0.1% grid) so nearby distinct veins never disappear
local function BuildFilteredZoneClusters(uiMapID, cfg)
	local raw = zoneRawSpawns[uiMapID]
	if not raw or #raw == 0 then return nil end

	local clusters = {}
	local byCoord = {}

	for i = 1, #raw do
		local entry = raw[i]
		local def = entry.def
		if NodeMatchesConfig(def, cfg) then
			local gx = floor(entry.x * 10 + 0.5)
			local gy = floor(entry.y * 10 + 0.5)
			local key = gx * 2000 + gy
			local cl = byCoord[key]
			if not cl then
				cl = {
					x = entry.x,
					y = entry.y,
					sumX = entry.x,
					sumY = entry.y,
					cnt = 1,
					best = def,
					names = { [def.name] = def.skill },
					nameList = { def.name },
				}
				byCoord[key] = cl
				clusters[#clusters + 1] = cl
			else
				cl.cnt = cl.cnt + 1
				cl.sumX = cl.sumX + entry.x
				cl.sumY = cl.sumY + entry.y
				cl.x = cl.sumX / cl.cnt
				cl.y = cl.sumY / cl.cnt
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

local function GetWorldOrePinSize(hovered)
	local detailScale = (WorldMapDetailFrame and WorldMapDetailFrame:GetScale()) or 1
	local inv = (detailScale and detailScale > 0) and (1 / detailScale) or 1
	local base = hovered and 19 or 15
	local sz = base * inv
	if sz < 2.5 then sz = 2.5 end
	return sz
end

function PathfinderOreVeins:RescaleWorldMapPins()
	local sz = GetWorldOrePinSize(false)
	for i = 1, #activeWorld do
		local p = activeWorld[i]
		p:SetSize(sz, sz)
		p:SetScale(1)
	end
end

local function OnPinEnter(self)
	if not self.isMinimap then
		local sz = GetWorldOrePinSize(true)
		self:SetSize(sz, sz)
	end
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
	if not self.isMinimap then
		local sz = GetWorldOrePinSize(false)
		self:SetSize(sz, sz)
	end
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
		if isMinimap then
			-- Hollow click-through tracking ring on Minimap:
			-- 1) Transparent center lets Blizzard's live yellow Find Minerals dot shine straight through
			-- 2) EnableMouse(false) lets mouse hover pass through to Blizzard's real live node tooltip!
			pin = CreateFrame("Frame", nil, Minimap)
			pin:SetSize(19, 19)
			pin:EnableMouse(false)
			pin.isMinimap = true
			pin.isSkinned = true

			local tex = pin:CreateTexture(nil, "OVERLAY")
			tex:SetAllPoints(pin)
			tex:SetTexture(ORE_RING_ICON)
			tex:SetTexCoord(0, 1, 0, 1)
			pin.tex = tex
		else
			pin = CreateFrame("Button", nil, WorldMapButton)
			pin:SetSize(15, 15)
			pin:EnableMouse(true)
			pin.isMinimap = false
			pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")
			pin:SetScript("OnClick", OnWorldPinClick)
			pin:SetScript("OnEnter", OnPinEnter)
			pin:SetScript("OnLeave", OnPinLeave)

			local tex = pin:CreateTexture(nil, "ARTWORK")
			tex:SetAllPoints(pin)
			tex:SetTexCoord(0, 1, 0, 1)
			pin.tex = tex
		end
	end
	return pin
end

local function ReleaseWorldPins()
	for i = #activeWorld, 1, -1 do
		local pin = activeWorld[i]
		activeWorld[i] = nil
		pin.cluster = nil
		pin.uiMapID = nil
		pin:Hide()
		worldPool[#worldPool + 1] = pin
	end
	lastWorldUiMapID = nil
	lastWorldPinCount = 0
end

local function RepositionWorldPins()
	if #activeWorld == 0 or not WorldMapButton then return end
	local mapW = WorldMapButton:GetWidth() or 0
	local mapH = WorldMapButton:GetHeight() or 0
	if mapW <= 0 or mapH <= 0 then return end
	if math.abs(mapW - lastWorldW) < 1 and math.abs(mapH - lastWorldH) < 1 then return end
	lastWorldW, lastWorldH = mapW, mapH
	for i = 1, #activeWorld do
		local pin = activeWorld[i]
		local cl = pin.cluster
		if cl then
			pin:ClearAllPoints()
			pin:SetPoint("CENTER", WorldMapButton, "TOPLEFT", (cl.x / 100) * mapW, -(cl.y / 100) * mapH)
		end
	end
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
		pin.pfFadeRange = nil
		pin.pfMaxAlpha = nil
		pin:SetAlpha(1)
		pin:Hide()
		miniPool[#miniPool + 1] = pin
	end
	lastMiniPlayerX = -1
	lastMiniPlayerY = -1
end

-- Rendering ---------------------------------------------------------

function PathfinderOreVeins:RefreshWorldMap(force)
	local cfg = GetConfig()
	if not cfg or not cfg.enabled then
		if lastWorldUiMapID ~= nil or #activeWorld > 0 then
			ReleaseWorldPins()
			self:UpdateMapButton()
			self:RefreshOreMenu()
		end
		return
	end
	if not WorldMapFrame or not WorldMapFrame:IsShown() then
		return
	end
	if not EnsureIndexBuilt() then return end

	local uiMapID = QuestieCompat and QuestieCompat.GetCurrentUiMapID and QuestieCompat.GetCurrentUiMapID()
	if not uiMapID or uiMapID <= 0 then
		if lastWorldUiMapID ~= nil then
			ReleaseWorldPins()
			self:UpdateMapButton()
			self:RefreshOreMenu()
		end
		return
	end
	if not force and lastWorldUiMapID == uiMapID then
		RepositionWorldPins()
		return
	end

	ReleaseWorldPins()
	lastWorldUiMapID = uiMapID

	local clusters = BuildFilteredZoneClusters(uiMapID, cfg)
	if not clusters or #clusters == 0 then
		self:UpdateMapButton()
		self:RefreshOreMenu()
		return
	end

	local mapW = WorldMapButton and WorldMapButton:GetWidth() or 0
	local mapH = WorldMapButton and WorldMapButton:GetHeight() or 0
	if mapW <= 0 or mapH <= 0 then
		self:UpdateMapButton()
		self:RefreshOreMenu()
		return
	end
	lastWorldW, lastWorldH = mapW, mapH

	local pinLvl = (WorldMapButton:GetFrameLevel() or 5) + 5
	for i = 1, #clusters do
		local cl = clusters[i]
		local pin = AcquirePin(false)
		pin.cluster = cl
		pin.uiMapID = uiMapID
		pin.tex:SetTexture(ResolveOreIcon(cl.best))
		pin:SetParent(WorldMapButton)
		pin:SetFrameLevel(pinLvl)
		local sz = GetWorldOrePinSize(false)
		pin:SetSize(sz, sz)
		pin:ClearAllPoints()
		pin:SetPoint("CENTER", WorldMapButton, "TOPLEFT", (cl.x / 100) * mapW, -(cl.y / 100) * mapH)
		pin:SetScale(1)
		pin:Show()
		activeWorld[#activeWorld + 1] = pin
	end
	lastWorldPinCount = #clusters
	self:UpdateMapButton()
	self:RefreshOreMenu()
end

function PathfinderOreVeins:RefreshMinimap(force)
	local cfg = GetConfig()
	if not cfg or not cfg.enabled or not cfg.minimap or IsInInstance() then
		ReleaseMinimapPins()
		lastMiniUiMapID = nil
		cachedMiniClusters = nil
		return
	end
	if not EnsureIndexBuilt() then return end

	local uiMapID, px, py = nil, nil, nil
	if QuestieCompat and QuestieCompat.GetCurrentPlayerPosition then
		uiMapID, px, py = QuestieCompat.GetCurrentPlayerPosition()
	end
	if not uiMapID or uiMapID <= 0 then
		ReleaseMinimapPins()
		lastMiniUiMapID = nil
		cachedMiniClusters = nil
		return
	end

	-- Normalize player coords to 0..100 to match cluster coordinates
	local px100 = (px and px <= 1) and (px * 100) or (px or 50)
	local py100 = (py and py <= 1) and (py * 100) or (py or 50)

	if force or lastMiniUiMapID ~= uiMapID or not cachedMiniClusters then
		lastMiniUiMapID = uiMapID
		cachedMiniClusters = BuildFilteredZoneClusters(uiMapID, cfg)
		force = true
	end

	if not force and lastMiniPlayerX >= 0 then
		local dx = px100 - lastMiniPlayerX
		local dy = py100 - lastMiniPlayerY
		if (dx * dx + dy * dy) < MINI_MOVE_THRESH then
			return
		end
	end

	ReleaseMinimapPins()
	lastMiniPlayerX = px100
	lastMiniPlayerY = py100

	local clusters = cachedMiniClusters
	if not clusters or #clusters == 0 then return end

	local HBDPins = QuestieCompat and QuestieCompat.HBDPins
	if not HBDPins then return end

	-- Spatial filter: only hand nearby nodes (~15-35 pins) to HBD instead of all 400 zone nodes!
	local miniLvl = (Minimap and Minimap:GetFrameLevel() or 2) + 2
	local style = cfg.miniStyle or "fade"
	local alpha = max(0.10, min(1.0, tonumber(cfg.miniAlpha) or 0.55))
	for i = 1, #clusters do
		local cl = clusters[i]
		local dx = cl.x - px100
		local dy = cl.y - py100
		if (dx * dx + dy * dy) <= MINI_RADIUS_SQ then
			local pin = AcquirePin(true)
			pin.cluster = cl
			pin.uiMapID = uiMapID
			if style == "rings" then
				pin.tex:SetTexture(ORE_RING_SHAPES[cl.best.key] or ORE_RING_ICON)
				local rgb = ORE_RING_COLORS[cl.best.key]
				if rgb then
					pin.tex:SetVertexColor(rgb[1], rgb[2], rgb[3], 1)
				else
					pin.tex:SetVertexColor(0.85, 0.90, 0.96, 1)
				end
				pin:SetSize(19, 19)
				pin.pfFadeRange = nil
				pin.pfMaxAlpha = nil
				pin:SetAlpha(alpha)
			else
				-- Crisp v2 World Map ore icons!
				-- "fade" fades from miniAlpha down to 0% inside Blizzard's 98-yd Find Minerals range;
				-- "icons" keeps them visible at your chosen translucent miniAlpha everywhere on the minimap!
				pin.tex:SetTexture(ResolveOreIcon(cl.best))
				pin.tex:SetVertexColor(1, 1, 1, 1)
				pin:SetSize(13, 13)
				pin.pfFadeRange = (style == "fade") and 98 or nil
				pin.pfMaxAlpha = alpha
				pin:SetAlpha(alpha)
			end
			activeMini[#activeMini + 1] = pin
			HBDPins:AddMinimapIconMap(HBD_REF_MINIMAP, pin, uiMapID, cl.x / 100, cl.y / 100, false, false)
			pin:SetFrameLevel(miniLvl)
		end
	end
end

function PathfinderOreVeins:RefreshAll(force)
	self:RefreshWorldMap(force)
	self:RefreshMinimap(force)
	self:UpdateMapButton()
	self:RefreshOreMenu()
	if PathfinderHub and PathfinderHub.RefreshPill then
		PathfinderHub:RefreshPill()
	end
end

-- WorldMap-Only Clean Obsidian Mining Panel -------------------------

local function StyleObsidian(frame, bgR, bgG, bgB, bgA, bdR, bdG, bdB)
	frame:SetBackdrop(BACKDROP_SOLID)
	frame:SetBackdropColor(bgR, bgG, bgB, bgA or 0.96)
	frame:SetBackdropBorderColor(bdR or 0.20, bdG or 0.22, bdB or 0.28, 1)
end

local function SetBtnColors(btn, bgR, bgG, bgB, bdR, bdG, bdB, hR, hG, hB)
	btn._bg = { bgR, bgG, bgB }
	btn._hover = { hR or min(1, bgR + 0.07), hG or min(1, bgG + 0.07), hB or min(1, bgB + 0.08) }
	btn:SetBackdropColor(bgR, bgG, bgB, 0.96)
	btn:SetBackdropBorderColor(bdR, bdG, bdB, 1)
end

local function HideMapTip(owner)
	if WorldMapTooltip and WorldMapTooltip:GetOwner() == owner then WorldMapTooltip:Hide() end
	if GameTooltip and GameTooltip:GetOwner() == owner then GameTooltip:Hide() end
end

local function CreateSmallBtn(parent, w, h, label, fontSize)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(w, h)
	StyleObsidian(b, 0.10, 0.11, 0.14, 0.96, 0.20, 0.22, 0.28)
	b._bg = { 0.10, 0.11, 0.14 }
	b._hover = { 0.17, 0.19, 0.24 }
	local fs = b:CreateFontString(nil, "OVERLAY")
	fs:SetFont(FONT_PATH, fontSize or 10, "")
	fs:SetPoint("CENTER", 0, 0)
	fs:SetText(label or "")
	fs:SetTextColor(0.88, 0.90, 0.94)
	b.fs = fs
	b:SetScript("OnEnter", function(self)
		local hv = self._hover or { 0.17, 0.19, 0.24 }
		self:SetBackdropColor(hv[1], hv[2], hv[3], 1)
		if self._tipTitle then
			local tip = WorldMapTooltip or GameTooltip
			if tip then
				tip:SetOwner(self, "ANCHOR_LEFT")
				tip:SetText(self._tipTitle, 1, 0.85, 0.2)
				if self._tipLines then
					for i = 1, #self._tipLines do
						tip:AddLine(self._tipLines[i], 0.84, 0.88, 0.95, true)
					end
				end
				tip:Show()
			end
		end
	end)
	b:SetScript("OnLeave", function(self)
		local bg = self._bg or { 0.10, 0.11, 0.14 }
		self:SetBackdropColor(bg[1], bg[2], bg[3], 0.96)
		HideMapTip(self)
	end)
	return b
end

local function SyncOreMenuLevels()
	if not oreMenuFrame then return end
	local base = oreMenuFrame:GetFrameLevel() or 120
	if oreMenuFrame.settingsCard then oreMenuFrame.settingsCard:SetFrameLevel(base + 1) end
	if oreMenuFrame.routeCard    then oreMenuFrame.routeCard:SetFrameLevel(base + 1) end
	if oreMenuFrame.presetHost   then oreMenuFrame.presetHost:SetFrameLevel(base + 1) end
	if oreMenuFrame.gridHost     then oreMenuFrame.gridHost:SetFrameLevel(base + 1) end
	if oreMenuFrame.allChildBtns then
		for i = 1, #oreMenuFrame.allChildBtns do
			oreMenuFrame.allChildBtns[i]:SetFrameLevel(base + 3)
		end
	end
	if oreMenuFrame.presetBtns then
		for i = 1, #oreMenuFrame.presetBtns do
			oreMenuFrame.presetBtns[i]:SetFrameLevel(base + 3)
		end
	end
	if oreMenuFrame.oreRows then
		for i = 1, #oreMenuFrame.oreRows do
			oreMenuFrame.oreRows[i]:SetFrameLevel(base + 3)
		end
	end
end

function PathfinderOreVeins:RefreshOreMenu()
	if not oreMenuFrame or not oreMenuFrame:IsShown() then return end
	local cfg = GetConfig()
	if not cfg then return end
	EnsureIndexBuilt()

	local f = oreMenuFrame

	-- Header accent + Master ON/OFF pill
	if cfg.enabled then
		f.topAccent:SetVertexColor(0.86, 0.66, 0.18, 0.95)
		SetBtnColors(f.btnMaster, 0.07, 0.20, 0.13, 0.18, 0.60, 0.34, 0.10, 0.27, 0.17)
		f.btnMaster.dot:SetVertexColor(0.28, 0.94, 0.52, 1)
		f.btnMaster.fs:SetText("|cff4ade80ON|r")
	else
		f.topAccent:SetVertexColor(0.32, 0.35, 0.42, 0.70)
		SetBtnColors(f.btnMaster, 0.16, 0.08, 0.09, 0.48, 0.20, 0.22, 0.22, 0.11, 0.12)
		f.btnMaster.dot:SetVertexColor(0.95, 0.42, 0.42, 1)
		f.btnMaster.fs:SetText("|cfff87171OFF|r")
	end

	-- Settings gear toggle appearance
	if f.settingsOpen then
		SetBtnColors(f.btnSettings, 0.18, 0.14, 0.05, 0.78, 0.60, 0.18, 0.24, 0.19, 0.08)
		f.btnSettings.icon:SetVertexColor(1.0, 0.84, 0.28, 1)
	else
		SetBtnColors(f.btnSettings, 0.10, 0.11, 0.14, 0.20, 0.22, 0.28, 0.17, 0.19, 0.24)
		f.btnSettings.icon:SetVertexColor(0.68, 0.72, 0.80, 0.95)
	end

	local uiMapID = QuestieCompat and QuestieCompat.GetCurrentUiMapID and QuestieCompat.GetCurrentUiMapID()
	local zCounts = (uiMapID and zoneCountsByKey[uiMapID]) or {}

	local rcfg = PathfinderOreRoutes and PathfinderOreRoutes.GetConfig and PathfinderOreRoutes.GetConfig()
	local activeRoute = PathfinderOreRoutes and PathfinderOreRoutes.GetRouteForMap and PathfinderOreRoutes:GetRouteForMap(uiMapID)
	local hasTurbo = PathfinderOreRoutes and PathfinderOreRoutes.HasTurboRoute and PathfinderOreRoutes:HasTurboRoute(uiMapID)
	local hasTwin = PathfinderOreRoutes and PathfinderOreRoutes.HasTwinRoute and PathfinderOreRoutes:HasTwinRoute(uiMapID)

	local y = -42

	-- 1) Collapsible Settings Drawer (hidden by default for zero clutter!)
	if f.settingsOpen then
		f.settingsCard:ClearAllPoints()
		f.settingsCard:SetPoint("TOPLEFT", f, "TOPLEFT", 10, y)
		f.settingsCard:Show()

		if cfg.minimap then
			SetBtnColors(f.btnMini, 0.07, 0.19, 0.13, 0.18, 0.56, 0.32, 0.11, 0.26, 0.18)
			f.btnMini.fs:SetText("|cff4ade80ON|r")
		else
			SetBtnColors(f.btnMini, 0.10, 0.11, 0.14, 0.22, 0.24, 0.30, 0.16, 0.18, 0.22)
			f.btnMini.fs:SetText("|cff9ca3afOFF|r")
		end

		local curStyle = cfg.miniStyle or "icons"
		for _, pair in ipairs({
			{ btn = f.btnStyleFade,  key = "fade"  },
			{ btn = f.btnStyleIcons, key = "icons" },
			{ btn = f.btnStyleRings, key = "rings" },
		}) do
			if curStyle == pair.key then
				SetBtnColors(pair.btn, 0.07, 0.19, 0.24, 0.20, 0.68, 0.84, 0.11, 0.25, 0.31)
				pair.btn.fs:SetTextColor(0.88, 0.98, 1.0)
			else
				SetBtnColors(pair.btn, 0.09, 0.10, 0.13, 0.19, 0.21, 0.26, 0.15, 0.17, 0.22)
				pair.btn.fs:SetTextColor(0.62, 0.66, 0.74)
			end
		end

		local pct = floor((tonumber(cfg.miniAlpha) or 0.70) * 100 + 0.5)
		f.alphaVal:SetText(format("%d%%", pct))

		local miniLineOn = rcfg and rcfg.minimap
		if miniLineOn then
			SetBtnColors(f.btnMiniRoute, 0.07, 0.19, 0.24, 0.18, 0.62, 0.78, 0.11, 0.25, 0.31)
			f.btnMiniRoute.fs:SetText("|cff38bdf8ON|r")
		else
			SetBtnColors(f.btnMiniRoute, 0.10, 0.11, 0.14, 0.22, 0.24, 0.30, 0.16, 0.18, 0.22)
			f.btnMiniRoute.fs:SetText("|cff9ca3afOFF|r")
		end

		y = y - 104 - 8
	else
		f.settingsCard:Hide()
	end

	-- 2) Farm Route Card (ONLY shown in zones with an optimal farm loop!)
	if activeRoute and PathfinderOreRoutes then
		local rOn = rcfg and rcfg.enabled
		local aOn = PathfinderOreRoutes.IsArrowActive and PathfinderOreRoutes:IsArrowActive()
		local isRev = rcfg and rcfg.reverse
		local isTwin = activeRoute.isTwin == true
		local isTurbo = activeRoute.isTurbo == true
		local m = floor(activeRoute.lapSec / 60)
		local s = activeRoute.lapSec - m * 60

		if rOn then
			if isTwin then
				f.routeCard:SetBackdropBorderColor(0.16, 0.56, 0.34, 1)
			elseif isTurbo then
				f.routeCard:SetBackdropBorderColor(0.56, 0.42, 0.14, 1)
			else
				f.routeCard:SetBackdropBorderColor(0.14, 0.44, 0.56, 1)
			end
		else
			f.routeCard:SetBackdropBorderColor(0.18, 0.20, 0.26, 1)
		end

		local tagCol = isTwin and "|cff4ade80" or (isTurbo and "|cfffacc15" or "|cff38bdf8")
		local hdrLbl = isTwin and "|cff4ade80TWIN LOOP|r" or "|cff94a3b8FARM ROUTE|r"
		f.routeTitle:SetText(format("%s  %s%dm%02ds · %d/%d|r", hdrLbl, tagCol, m, s, activeRoute.covered, activeRoute.ores))

		if rOn then
			if isTwin then
				SetBtnColors(f.btnRouteLine, 0.06, 0.20, 0.12, 0.18, 0.68, 0.38, 0.09, 0.27, 0.17)
				f.btnRouteLine.fs:SetText("Line: |cff4ade80ON|r")
			elseif isTurbo then
				SetBtnColors(f.btnRouteLine, 0.20, 0.15, 0.04, 0.76, 0.58, 0.16, 0.27, 0.20, 0.06)
				f.btnRouteLine.fs:SetText("Line: |cfffacc15ON|r")
			else
				SetBtnColors(f.btnRouteLine, 0.06, 0.17, 0.22, 0.18, 0.64, 0.80, 0.09, 0.23, 0.29)
				f.btnRouteLine.fs:SetText("Line: |cff38bdf8ON|r")
			end
		else
			SetBtnColors(f.btnRouteLine, 0.09, 0.10, 0.13, 0.20, 0.22, 0.28, 0.15, 0.17, 0.22)
			f.btnRouteLine.fs:SetText("Line: |cff9ca3afOFF|r")
		end

		-- Big unmistakable primary CTA button
		if aOn then
			SetBtnColors(f.btnArrow, 0.24, 0.15, 0.04, 0.90, 0.68, 0.16, 0.32, 0.21, 0.06)
			f.btnArrow.fs:SetText("|cfffacc15Stop Farming Arrow|r")
		else
			SetBtnColors(f.btnArrow, 0.07, 0.22, 0.15, 0.20, 0.72, 0.45, 0.10, 0.30, 0.20)
			f.btnArrow.fs:SetText("|cffecfdf5Start Farming Arrow|r")
		end

		-- Mode choice row: 3-way [Full | Turbo | Twin] when zone has Twin, 2-way [Full 100% | Turbo +XX%] when Turbo only!
		if hasTwin then
			f.btnModeFull:SetWidth(56)
			f.btnModeTurbo:SetWidth(58)
			f.btnModeTwin:SetWidth(56)
			f.btnModeFull:Show()
			f.btnModeTurbo:Show()
			f.btnModeTwin:Show()
			f.routeSubInfo:Hide()

			local twRoute = PathfinderOreRoutes.GetTwinRouteForMap and PathfinderOreRoutes:GetTwinRouteForMap(uiMapID)
			if twRoute then
				local tm = floor(twRoute.lapSec / 60)
				local ts = twRoute.lapSec - tm * 60
				f.btnModeTwin._tipTitle = "Twin Cross-Zone: " .. twRoute.name:gsub(" %(Twin%)", "")
				f.btnModeTwin._tipLines = {
					format("%d open-air ores · ~%dm%02ds · seamless cross-border loop", twRoute.covered, tm, ts),
					(twRoute.key == "sb_wg") and "Auto-skips Wintergrasp during active WG battles!" or "Zero caves · 100% Wintergrasp-battle-safe!",
				}
			end

			if isTwin then
				SetBtnColors(f.btnModeFull,  0.09, 0.10, 0.13, 0.20, 0.22, 0.28, 0.14, 0.16, 0.21)
				f.btnModeFull.fs:SetText("|cff9ca3afFull|r")
				SetBtnColors(f.btnModeTurbo, 0.09, 0.10, 0.13, 0.20, 0.22, 0.28, 0.14, 0.16, 0.21)
				f.btnModeTurbo.fs:SetText("|cff9ca3afTurbo|r")
				SetBtnColors(f.btnModeTwin,  0.06, 0.20, 0.12, 0.20, 0.72, 0.42, 0.09, 0.27, 0.17)
				f.btnModeTwin.fs:SetText("|cff4ade80Twin|r")
			elseif isTurbo then
				SetBtnColors(f.btnModeFull,  0.09, 0.10, 0.13, 0.20, 0.22, 0.28, 0.14, 0.16, 0.21)
				f.btnModeFull.fs:SetText("|cff9ca3afFull|r")
				SetBtnColors(f.btnModeTurbo, 0.22, 0.16, 0.04, 0.86, 0.64, 0.16, 0.29, 0.21, 0.06)
				f.btnModeTurbo.fs:SetText("|cfffacc15Turbo|r")
				SetBtnColors(f.btnModeTwin,  0.09, 0.10, 0.13, 0.20, 0.22, 0.28, 0.14, 0.16, 0.21)
				f.btnModeTwin.fs:SetText("|cff9ca3afTwin|r")
			else
				SetBtnColors(f.btnModeFull,  0.06, 0.17, 0.23, 0.20, 0.68, 0.84, 0.09, 0.23, 0.30)
				f.btnModeFull.fs:SetText("|cff38bdf8Full|r")
				SetBtnColors(f.btnModeTurbo, 0.09, 0.10, 0.13, 0.20, 0.22, 0.28, 0.14, 0.16, 0.21)
				f.btnModeTurbo.fs:SetText("|cff9ca3afTurbo|r")
				SetBtnColors(f.btnModeTwin,  0.09, 0.10, 0.13, 0.20, 0.22, 0.28, 0.14, 0.16, 0.21)
				f.btnModeTwin.fs:SetText("|cff9ca3afTwin|r")
			end
			f.btnFlip:SetWidth(43)
			f.btnFlip.fs:SetText(isRev and "CCW" or "CW")
		elseif hasTurbo then
			f.btnModeFull:SetWidth(84)
			f.btnModeTurbo:SetWidth(86)
			f.btnModeFull:Show()
			f.btnModeTurbo:Show()
			f.btnModeTwin:Hide()
			f.routeSubInfo:Hide()
			local tRoute = PathfinderOreRoutes.TURBO_ROUTES and PathfinderOreRoutes.TURBO_ROUTES[uiMapID]
			local tLbl = (tRoute and tRoute.gainPct and tRoute.gainPct >= 1) and format("Turbo +%d%%", floor(tRoute.gainPct + 0.5)) or "Turbo"
			if isTurbo then
				SetBtnColors(f.btnModeFull, 0.09, 0.10, 0.13, 0.20, 0.22, 0.28, 0.14, 0.16, 0.21)
				f.btnModeFull.fs:SetText("|cff9ca3afFull 100%|r")
				SetBtnColors(f.btnModeTurbo, 0.22, 0.16, 0.04, 0.86, 0.64, 0.16, 0.29, 0.21, 0.06)
				f.btnModeTurbo.fs:SetText("|cfffacc15" .. tLbl .. "|r")
			else
				SetBtnColors(f.btnModeFull, 0.06, 0.17, 0.23, 0.20, 0.68, 0.84, 0.09, 0.23, 0.30)
				f.btnModeFull.fs:SetText("|cff38bdf8Full 100%|r")
				SetBtnColors(f.btnModeTurbo, 0.09, 0.10, 0.13, 0.20, 0.22, 0.28, 0.14, 0.16, 0.21)
				f.btnModeTurbo.fs:SetText("|cff9ca3af" .. tLbl .. "|r")
			end
			f.btnFlip:SetWidth(43)
			f.btnFlip.fs:SetText(isRev and "CCW" or "CW")
		else
			f.btnModeFull:Hide()
			f.btnModeTurbo:Hide()
			f.btnModeTwin:Hide()
			f.routeSubInfo:Show()
			f.routeSubInfo:SetText(format("|cff94a3b8%d pts · %.1f nodes/min|r", #activeRoute.pts, activeRoute.opm))
			f.btnFlip:SetWidth(58)
			f.btnFlip.fs:SetText(isRev and "Dir: CCW" or "Dir: CW")
		end

		-- Optional Live Session telemetry strip (only appears once farming starts)
		local st = PathfinderOreRoutes.GetLiveStats and PathfinderOreRoutes:GetLiveStats()
		local cardH = 86
		if st and (st.ores > 0 or st.active) then
			cardH = 104
			if st.ores > 0 then
				f.btnStats.fs:SetText(format("|cff4ade80%d ores|r  ·  |cfffacc15~%d/hr|r  |cff94a3b8(Laps: %d)|r", st.ores, st.perHr, st.laps))
			else
				f.btnStats.fs:SetText(format("|cff94a3b8Farming active · Laps: %d · click for stats|r", st.laps))
			end
			f.btnStats:Show()
		else
			f.btnStats:Hide()
		end

		f.routeCard:SetHeight(cardH)
		f.routeCard:ClearAllPoints()
		f.routeCard:SetPoint("TOPLEFT", f, "TOPLEFT", 10, y)
		f.routeCard:Show()
		y = y - cardH - 10
	else
		f.routeCard:Hide()
	end

	-- 3) Ores Section Header + quiet Show All / This Zone toggle
	f.oresHeader:ClearAllPoints()
	f.oresHeader:SetPoint("TOPLEFT", f, "TOPLEFT", 11, y - 3)
	f.btnZoneToggle:ClearAllPoints()
	f.btnZoneToggle:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, y)
	if cfg.zoneOnlyMenu then
		f.oresHeader:SetText("|cff94a3b8ORES IN ZONE|r")
		SetBtnColors(f.btnZoneToggle, 0.08, 0.09, 0.12, 0.18, 0.20, 0.26, 0.14, 0.16, 0.21)
		f.btnZoneToggle.fs:SetText("|cff94a3b8Show All|r")
	else
		f.oresHeader:SetText("|cff94a3b8ALL ORES|r")
		SetBtnColors(f.btnZoneToggle, 0.16, 0.13, 0.05, 0.62, 0.48, 0.16, 0.22, 0.18, 0.07)
		f.btnZoneToggle.fs:SetText("|cfffacc15This Zone|r")
	end
	y = y - 22

	-- 4) Expansion Quick Presets (ONLY shown when expanded to Show All!)
	if not cfg.zoneOnlyMenu then
		f.presetHost:ClearAllPoints()
		f.presetHost:SetPoint("TOPLEFT", f, "TOPLEFT", 10, y)
		f.presetHost:Show()
		y = y - 24
	else
		f.presetHost:Hide()
	end

	-- 5) 2-Column Ore Cards
	f.gridHost:ClearAllPoints()
	f.gridHost:SetPoint("TOPLEFT", f, "TOPLEFT", 10, y)

	local shown = 0
	for i, cat in ipairs(ORE_CATEGORIES) do
		local row = f.oreRows[i]
		local cnt = zCounts[cat.key] or 0
		if cfg.zoneOnlyMenu and cnt == 0 then
			row:Hide()
		else
			shown = shown + 1
			local colIdx = (shown - 1) % 2
			local rowIdx = floor((shown - 1) / 2)
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", f.gridHost, "TOPLEFT", colIdx * 121, -rowIdx * 28)
			row.icon:SetTexture(ResolveOreIcon(cat))

			local on = cfg.selected[cat.key] == true
			if on then
				local bg = cnt > 0 and { 0.09, 0.13, 0.11 } or { 0.08, 0.10, 0.10 }
				row._bg = bg
				row:SetBackdropColor(bg[1], bg[2], bg[3], 0.98)
				row:SetBackdropBorderColor(cnt > 0 and 0.20 or 0.16, cnt > 0 and 0.50 or 0.30, cnt > 0 and 0.28 or 0.20, 1)
				row.chk:SetVertexColor(0.26, 0.90, 0.48, 1)
				row.icon:SetDesaturated(false)
				row.icon:SetAlpha(cnt > 0 and 1.0 or 0.65)
			else
				row._bg = { 0.07, 0.075, 0.095 }
				row:SetBackdropColor(0.07, 0.075, 0.095, 0.94)
				row:SetBackdropBorderColor(0.15, 0.16, 0.20, 1)
				row.chk:SetVertexColor(0.24, 0.25, 0.30, 0.55)
				row.icon:SetDesaturated(true)
				row.icon:SetAlpha(0.42)
			end

			row.label:SetText(cat.label)
			if cnt > 0 then
				row.label:SetTextColor(on and 0.95 or 0.62, on and 0.96 or 0.64, on and 0.98 or 0.70)
				row.count:SetText(tostring(cnt))
				row.count:SetTextColor(on and 0.98 or 0.58, on and 0.80 or 0.52, on and 0.22 or 0.24)
			else
				row.label:SetTextColor(on and 0.58 or 0.40, on and 0.60 or 0.42, on and 0.66 or 0.46)
				row.count:SetText("")
			end
			row:Show()
		end
	end

	local gridH
	if shown == 0 then
		gridH = 26
		f.emptyMsg:Show()
	else
		local numRows = floor((shown + 1) / 2)
		gridH = numRows * 28 - 4
		f.emptyMsg:Hide()
	end
	f.gridHost:SetHeight(gridH)
	f:SetHeight((-y) + gridH + 10)
	SyncOreMenuLevels()
end

local function CreateOreMenu()
	if oreMenuFrame or not WorldMapScrollFrame then return oreMenuFrame end

	local f = CreateFrame("Frame", "PathfinderOreFilterMenu", WorldMapScrollFrame)
	f:SetWidth(256)
	f:SetHeight(200)
	f:SetFrameStrata("FULLSCREEN_DIALOG")
	f:SetFrameLevel((WorldMapScrollFrame:GetFrameLevel() or 10) + 120)
	f:EnableMouse(true)
	StyleObsidian(f, 0.05, 0.055, 0.075, 0.98, 0.20, 0.22, 0.28)
	f.settingsOpen = false
	f.allChildBtns = {}

	local function RegBtn(b)
		tinsert(f.allChildBtns, b)
		return b
	end

	-- Subtle 2px Obsidian top accent bar
	local topAccent = f:CreateTexture(nil, "OVERLAY")
	topAccent:SetHeight(2)
	topAccent:SetPoint("TOPLEFT", 1, -1)
	topAccent:SetPoint("TOPRIGHT", -1, -1)
	topAccent:SetTexture("Interface\\Buttons\\WHITE8X8")
	topAccent:SetVertexColor(0.86, 0.66, 0.18, 0.95)
	f.topAccent = topAccent

	-- Header Bar (34px)
	local hdrIcon = f:CreateTexture(nil, "ARTWORK")
	hdrIcon:SetSize(15, 15)
	hdrIcon:SetPoint("TOPLEFT", 10, -10)
	hdrIcon:SetTexture(PICKAXE_ICON)
	hdrIcon:SetTexCoord(0, 1, 0, 1)

	local title = f:CreateFontString(nil, "OVERLAY")
	title:SetFont(FONT_PATH, 11.5, "")
	title:SetPoint("LEFT", hdrIcon, "RIGHT", 6, 0)
	title:SetTextColor(0.95, 0.96, 0.98)
	title:SetText("Mining")

	local closeBtn = RegBtn(CreateSmallBtn(f, 20, 20, "x", 10.5))
	closeBtn:SetPoint("TOPRIGHT", -10, -8)
	SetBtnColors(closeBtn, 0.09, 0.10, 0.13, 0.19, 0.21, 0.26, 0.28, 0.11, 0.13)
	closeBtn.fs:SetTextColor(0.72, 0.75, 0.82)
	closeBtn:SetScript("OnClick", function() f:Hide() end)

	local btnSettings = RegBtn(CreateSmallBtn(f, 20, 20, ""))
	btnSettings:SetPoint("RIGHT", closeBtn, "LEFT", -4, 0)
	local gearTex = btnSettings:CreateTexture(nil, "ARTWORK")
	gearTex:SetSize(13, 13)
	gearTex:SetPoint("CENTER", 0, 0)
	gearTex:SetTexture(SETTINGS_ICON)
	gearTex:SetVertexColor(0.68, 0.72, 0.80, 0.95)
	btnSettings.icon = gearTex
	btnSettings._tipTitle = "Display Settings"
	btnSettings._tipLines = { "Minimap pins, style, opacity & minimap route line" }
	btnSettings:SetScript("OnClick", function()
		f.settingsOpen = not f.settingsOpen
		PathfinderOreVeins:RefreshOreMenu()
	end)
	f.btnSettings = btnSettings

	local btnMaster = RegBtn(CreateSmallBtn(f, 48, 20, ""))
	btnMaster:SetPoint("RIGHT", btnSettings, "LEFT", -4, 0)
	local mDot = btnMaster:CreateTexture(nil, "ARTWORK")
	mDot:SetSize(5, 5)
	mDot:SetPoint("LEFT", 8, 0)
	mDot:SetTexture("Interface\\Buttons\\WHITE8X8")
	btnMaster.dot = mDot
	btnMaster.fs:ClearAllPoints()
	btnMaster.fs:SetPoint("LEFT", mDot, "RIGHT", 5, 0)
	btnMaster._tipTitle = "Ore Pins Master Toggle"
	btnMaster._tipLines = { "Turn all ore icons ON or OFF on the map" }
	btnMaster:SetScript("OnClick", function()
		local cfg = GetConfig()
		if not cfg then return end
		cfg.enabled = not cfg.enabled
		PathfinderOreVeins:RefreshAll(true)
	end)
	f.btnMaster = btnMaster

	local hdrLine = f:CreateTexture(nil, "ARTWORK")
	hdrLine:SetHeight(1)
	hdrLine:SetPoint("TOPLEFT", 10, -35)
	hdrLine:SetPoint("TOPRIGHT", -10, -35)
	hdrLine:SetTexture("Interface\\Buttons\\WHITE8X8")
	hdrLine:SetVertexColor(0.16, 0.18, 0.24, 1)

	-- 1) Collapsible Settings Drawer (hidden by default!)
	local settingsCard = CreateFrame("Frame", nil, f)
	settingsCard:SetSize(236, 104)
	StyleObsidian(settingsCard, 0.075, 0.082, 0.105, 0.98, 0.24, 0.22, 0.18)
	settingsCard:Hide()
	f.settingsCard = settingsCard

	local function AddSettingLabel(text, yOff)
		local lbl = settingsCard:CreateFontString(nil, "OVERLAY")
		lbl:SetFont(FONT_PATH, 9.5, "")
		lbl:SetPoint("TOPLEFT", 9, yOff)
		lbl:SetTextColor(0.76, 0.80, 0.86)
		lbl:SetText(text)
		return lbl
	end

	AddSettingLabel("Minimap Pins", -11)
	local btnMini = RegBtn(CreateSmallBtn(settingsCard, 48, 18, "ON", 9.5))
	btnMini:SetPoint("TOPRIGHT", -8, -8)
	btnMini:SetScript("OnClick", function()
		local cfg = GetConfig()
		if not cfg then return end
		cfg.minimap = not cfg.minimap
		PathfinderOreVeins:RefreshAll(true)
	end)
	f.btnMini = btnMini

	AddSettingLabel("Pin Style", -35)
	local btnStyleRings = RegBtn(CreateSmallBtn(settingsCard, 42, 18, "Rings", 9))
	btnStyleRings:SetPoint("TOPRIGHT", -8, -32)
	btnStyleRings._tipTitle = "Hollow Rings"
	btnStyleRings._tipLines = { "Shows hollow rings so Blizzard's yellow mining dot pops in the center" }
	btnStyleRings:SetScript("OnClick", function()
		local cfg = GetConfig()
		if not cfg then return end
		cfg.miniStyle = "rings"
		cfg.minimap = true
		PathfinderOreVeins:RefreshAll(true)
	end)
	f.btnStyleRings = btnStyleRings

	local btnStyleIcons = RegBtn(CreateSmallBtn(settingsCard, 42, 18, "Icons", 9))
	btnStyleIcons:SetPoint("RIGHT", btnStyleRings, "LEFT", -1, 0)
	btnStyleIcons._tipTitle = "Translucent Icons"
	btnStyleIcons._tipLines = { "Always show translucent ore icons at your chosen opacity" }
	btnStyleIcons:SetScript("OnClick", function()
		local cfg = GetConfig()
		if not cfg then return end
		cfg.miniStyle = "icons"
		cfg.minimap = true
		PathfinderOreVeins:RefreshAll(true)
	end)
	f.btnStyleIcons = btnStyleIcons

	local btnStyleFade = RegBtn(CreateSmallBtn(settingsCard, 42, 18, "Fade", 9))
	btnStyleFade:SetPoint("RIGHT", btnStyleIcons, "LEFT", -1, 0)
	btnStyleFade._tipTitle = "Auto-Fade Near Dot"
	btnStyleFade._tipLines = { "Fades ore icons out as you get close so Blizzard's yellow dot stays 100% clear" }
	btnStyleFade:SetScript("OnClick", function()
		local cfg = GetConfig()
		if not cfg then return end
		cfg.miniStyle = "fade"
		cfg.minimap = true
		PathfinderOreVeins:RefreshAll(true)
	end)
	f.btnStyleFade = btnStyleFade

	AddSettingLabel("Pin Opacity", -59)
	local btnAlphaUp = RegBtn(CreateSmallBtn(settingsCard, 20, 18, "+", 10))
	btnAlphaUp:SetPoint("TOPRIGHT", -8, -56)
	btnAlphaUp:SetScript("OnClick", function()
		local cfg = GetConfig()
		if not cfg then return end
		cfg.miniAlpha = min(1.00, floor(((cfg.miniAlpha or 0.70) + 0.10) * 100 + 0.5) / 100)
		PathfinderOreVeins:RefreshAll(true)
	end)

	local alphaVal = settingsCard:CreateFontString(nil, "OVERLAY")
	alphaVal:SetFont(FONT_PATH, 9.5, "")
	alphaVal:SetWidth(34)
	alphaVal:SetJustifyH("CENTER")
	alphaVal:SetPoint("RIGHT", btnAlphaUp, "LEFT", -2, 0)
	alphaVal:SetTextColor(0.95, 0.96, 0.98)
	alphaVal:SetText("70%")
	f.alphaVal = alphaVal

	local btnAlphaDown = RegBtn(CreateSmallBtn(settingsCard, 20, 18, "-", 10))
	btnAlphaDown:SetPoint("RIGHT", alphaVal, "LEFT", -2, 0)
	btnAlphaDown:SetScript("OnClick", function()
		local cfg = GetConfig()
		if not cfg then return end
		cfg.miniAlpha = max(0.10, floor(((cfg.miniAlpha or 0.70) - 0.10) * 100 + 0.5) / 100)
		PathfinderOreVeins:RefreshAll(true)
	end)

	AddSettingLabel("Minimap Route Line", -83)
	local btnMiniRoute = RegBtn(CreateSmallBtn(settingsCard, 48, 18, "ON", 9.5))
	btnMiniRoute:SetPoint("TOPRIGHT", -8, -80)
	btnMiniRoute:SetScript("OnClick", function()
		if not PathfinderOreRoutes then return end
		local rcfg = PathfinderOreRoutes.GetConfig and PathfinderOreRoutes.GetConfig()
		if not rcfg then return end
		rcfg.minimap = not rcfg.minimap
		PathfinderOreRoutes:RefreshAll(true)
	end)
	f.btnMiniRoute = btnMiniRoute

	-- 2) Farm Route Card (recessed Obsidian card with 1 clear primary CTA)
	local routeCard = CreateFrame("Frame", nil, f)
	routeCard:SetSize(236, 86)
	StyleObsidian(routeCard, 0.075, 0.082, 0.105, 0.96, 0.16, 0.42, 0.54)
	routeCard:Hide()
	f.routeCard = routeCard

	local routeTitle = routeCard:CreateFontString(nil, "OVERLAY")
	routeTitle:SetFont(FONT_PATH, 9, "")
	routeTitle:SetPoint("TOPLEFT", 9, -9)
	routeTitle:SetText("|cff94a3b8FARM ROUTE|r")
	f.routeTitle = routeTitle

	local btnRouteLine = RegBtn(CreateSmallBtn(routeCard, 56, 17, "Line: ON", 9))
	btnRouteLine:SetPoint("TOPRIGHT", -9, -6)
	btnRouteLine._tipTitle = "Show / Hide Route Line"
	btnRouteLine._tipLines = { "Toggles the glowing farm loop line on your World Map & Minimap" }
	btnRouteLine:SetScript("OnClick", function()
		if not PathfinderOreRoutes then return end
		local rcfg = PathfinderOreRoutes.GetConfig and PathfinderOreRoutes.GetConfig()
		if not rcfg then return end
		rcfg.enabled = not rcfg.enabled
		PathfinderOreRoutes:RefreshAll(true)
	end)
	f.btnRouteLine = btnRouteLine

	local btnArrow = RegBtn(CreateSmallBtn(routeCard, 218, 26, "Start Farming Arrow", 10.5))
	btnArrow:SetPoint("TOPLEFT", 9, -27)
	btnArrow._tipTitle = "Autopilot Farming Arrow"
	btnArrow._tipLines = { "Points your TomTom arrow around the loop automatically (infinite laps!)" }
	btnArrow:SetScript("OnClick", function()
		if not PathfinderOreRoutes then return end
		if PathfinderOreRoutes:IsArrowActive() then
			PathfinderOreRoutes:StopLoopArrow()
		else
			local curMap = QuestieCompat and QuestieCompat.GetCurrentUiMapID and QuestieCompat.GetCurrentUiMapID()
			PathfinderOreRoutes:StartLoopArrow(curMap)
		end
	end)
	f.btnArrow = btnArrow

	local btnModeFull = RegBtn(CreateSmallBtn(routeCard, 56, 20, "Full", 9.5))
	btnModeFull:SetPoint("TOPLEFT", 9, -58)
	btnModeFull._tipTitle = "Full 100% Open-Air (Cyan)"
	btnModeFull._tipLines = { "Covers 100% of flyable open-air nodes (zero caves, zero solo pool-lock)" }
	btnModeFull:SetScript("OnClick", function()
		if PathfinderOreRoutes and PathfinderOreRoutes.SetMode then
			PathfinderOreRoutes:SetMode("full")
		end
	end)
	f.btnModeFull = btnModeFull

	local btnModeTurbo = RegBtn(CreateSmallBtn(routeCard, 58, 20, "Turbo", 9.5))
	btnModeTurbo:SetPoint("LEFT", btnModeFull, "RIGHT", 1, 0)
	btnModeTurbo._tipTitle = "Single-Zone Turbo Open-Air (Gold)"
	btnModeTurbo._tipLines = { "Fast high-density loop skipping slow cliffs & indoor caves" }
	btnModeTurbo:SetScript("OnClick", function()
		if PathfinderOreRoutes and PathfinderOreRoutes.SetMode then
			PathfinderOreRoutes:SetMode("turbo")
		end
	end)
	f.btnModeTurbo = btnModeTurbo

	local btnModeTwin = RegBtn(CreateSmallBtn(routeCard, 56, 20, "Twin", 9.5))
	btnModeTwin:SetPoint("LEFT", btnModeTurbo, "RIGHT", 1, 0)
	btnModeTwin._tipTitle = "Twin Cross-Zone Super-Loop (Green)"
	btnModeTwin._tipLines = { "Seamless 2-zone border-crossing loop (breaks peak-hour tailgating)" }
	btnModeTwin:SetScript("OnClick", function()
		if PathfinderOreRoutes and PathfinderOreRoutes.SetMode then
			PathfinderOreRoutes:SetMode("twin")
		end
	end)
	btnModeTwin:Hide()
	f.btnModeTwin = btnModeTwin

	local routeSubInfo = routeCard:CreateFontString(nil, "OVERLAY")
	routeSubInfo:SetFont(FONT_PATH, 9, "")
	routeSubInfo:SetPoint("TOPLEFT", 9, -63)
	routeSubInfo:SetText("")
	routeSubInfo:Hide()
	f.routeSubInfo = routeSubInfo

	local btnFlip = RegBtn(CreateSmallBtn(routeCard, 43, 20, "CW", 9.5))
	btnFlip:SetPoint("TOPRIGHT", -9, -58)
	btnFlip._tipTitle = "Reverse Direction"
	btnFlip._tipLines = { "Switch loop direction between Clockwise (CW) and Counter-Clockwise (CCW)" }
	btnFlip:SetScript("OnClick", function()
		if PathfinderOreRoutes then PathfinderOreRoutes:FlipDirection() end
	end)
	f.btnFlip = btnFlip

	local btnStats = RegBtn(CreateSmallBtn(routeCard, 218, 17, "", 9))
	btnStats:SetPoint("TOPLEFT", 9, -82)
	SetBtnColors(btnStats, 0.06, 0.07, 0.09, 0.14, 0.16, 0.21, 0.11, 0.13, 0.18)
	btnStats._tipTitle = "Live Farming Stats"
	btnStats._tipLines = { "Click to print your Cobalt / Saronite / Titanium breakdown to chat" }
	btnStats:SetScript("OnClick", function()
		if PathfinderOreRoutes and PathfinderOreRoutes.PrintStats then
			PathfinderOreRoutes:PrintStats()
		end
	end)
	btnStats:Hide()
	f.btnStats = btnStats

	-- 3) Ores Section Header + quiet Show All toggle
	local oresHeader = f:CreateFontString(nil, "OVERLAY")
	oresHeader:SetFont(FONT_PATH, 9, "")
	oresHeader:SetText("|cff94a3b8ORES IN ZONE|r")
	f.oresHeader = oresHeader

	local btnZoneToggle = RegBtn(CreateSmallBtn(f, 62, 17, "Show All", 9))
	btnZoneToggle._tipTitle = "Filter Ore List"
	btnZoneToggle._tipLines = { "Switch between only ores in this zone or the full Classic/TBC/WotLK ore list" }
	btnZoneToggle:SetScript("OnClick", function()
		local cfg = GetConfig()
		if not cfg then return end
		cfg.zoneOnlyMenu = not cfg.zoneOnlyMenu
		PathfinderOreVeins:RefreshOreMenu()
	end)
	f.btnZoneToggle = btnZoneToggle

	-- 4) Expansion Quick Presets (hidden unless Show All is active!)
	local presetHost = CreateFrame("Frame", nil, f)
	presetHost:SetSize(236, 20)
	presetHost:Hide()
	f.presetHost = presetHost

	local presets = {
		{ label = "All",     mode = "all",     w = 36 },
		{ label = "WotLK",   mode = "wotlk",   w = 50 },
		{ label = "TBC",     mode = "tbc",     w = 40 },
		{ label = "Classic", mode = "classic", w = 52 },
		{ label = "None",    mode = "none",    w = 42 },
	}
	local prevBtn = nil
	f.presetBtns = {}
	for _, p in ipairs(presets) do
		local pb = CreateSmallBtn(presetHost, p.w, 19, p.label, 9.5)
		tinsert(f.presetBtns, pb)
		if not prevBtn then
			pb:SetPoint("TOPLEFT", presetHost, "TOPLEFT", 0, 0)
		else
			pb:SetPoint("LEFT", prevBtn, "RIGHT", 4, 0)
		end
		pb:SetScript("OnClick", function()
			local cfg = GetConfig()
			if not cfg then return end
			for _, cat in ipairs(ORE_CATEGORIES) do
				if p.mode == "all" then
					cfg.selected[cat.key] = true
				elseif p.mode == "none" then
					cfg.selected[cat.key] = false
				else
					cfg.selected[cat.key] = (cat.tier == p.mode)
				end
			end
			if p.mode ~= "none" then cfg.enabled = true end
			PathfinderOreVeins:RefreshAll(true)
		end)
		prevBtn = pb
	end

	-- 5) 2-Column Ore Cards
	local gridHost = CreateFrame("Frame", nil, f)
	gridHost:SetWidth(236)
	gridHost:SetHeight(60)
	f.gridHost = gridHost

	local emptyMsg = gridHost:CreateFontString(nil, "OVERLAY")
	emptyMsg:SetFont(FONT_PATH, 9.5, "")
	emptyMsg:SetPoint("CENTER", 0, 0)
	emptyMsg:SetTextColor(0.55, 0.58, 0.65)
	emptyMsg:SetText("No ore veins in this zone.")
	emptyMsg:Hide()
	f.emptyMsg = emptyMsg

	f.oreRows = {}
	for i, cat in ipairs(ORE_CATEGORIES) do
		local row = CreateFrame("Button", nil, gridHost)
		row:SetSize(115, 24)
		row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		StyleObsidian(row, 0.08, 0.09, 0.11, 0.96, 0.18, 0.20, 0.24)

		local chk = row:CreateTexture(nil, "ARTWORK")
		chk:SetSize(3, 16)
		chk:SetPoint("LEFT", 3, 0)
		chk:SetTexture("Interface\\Buttons\\WHITE8X8")
		row.chk = chk

		local icon = row:CreateTexture(nil, "ARTWORK")
		icon:SetSize(16, 16)
		icon:SetPoint("LEFT", chk, "RIGHT", 5, 0)
		icon:SetTexCoord(0, 1, 0, 1)
		row.icon = icon

		local count = row:CreateFontString(nil, "OVERLAY")
		count:SetFont(FONT_PATH, 9.5, "")
		count:SetPoint("RIGHT", -6, 0)
		count:SetJustifyH("RIGHT")
		row.count = count

		local lbl = row:CreateFontString(nil, "OVERLAY")
		lbl:SetFont(FONT_PATH, 10, "")
		lbl:SetPoint("LEFT", icon, "RIGHT", 5, 0)
		lbl:SetPoint("RIGHT", count, "LEFT", -3, 0)
		lbl:SetJustifyH("LEFT")
		row.label = lbl

		row:SetScript("OnClick", function(_, mouseBtn)
			local cfg = GetConfig()
			if not cfg then return end
			if mouseBtn == "RightButton" then
				for _, c2 in ipairs(ORE_CATEGORIES) do
					cfg.selected[c2.key] = (c2.key == cat.key)
				end
				cfg.enabled = true
			else
				cfg.selected[cat.key] = not cfg.selected[cat.key]
				if cfg.selected[cat.key] then cfg.enabled = true end
			end
			PathfinderOreVeins:RefreshAll(true)
		end)
		row:SetScript("OnEnter", function(self)
			self:SetBackdropColor(0.15, 0.17, 0.22, 1)
			local tip = WorldMapTooltip or GameTooltip
			if tip then
				tip:SetOwner(self, "ANCHOR_LEFT")
				tip:SetText(cat.label .. " Ore", 1, 0.85, 0.2)
				tip:AddLine(format("Mining Skill: %d+", cat.skill), 0.72, 0.88, 1.0)
				tip:AddLine("Left-Click: Toggle ON / OFF", 0.4, 1.0, 0.5)
				tip:AddLine("Right-Click: Show ONLY " .. cat.label, 0.4, 0.85, 1.0)
				tip:Show()
			end
		end)
		row:SetScript("OnLeave", function(self)
			if self._bg then
				self:SetBackdropColor(self._bg[1], self._bg[2], self._bg[3], 0.96)
			end
			HideMapTip(self)
		end)

		f.oreRows[i] = row
	end

	f:Hide()
	oreMenuFrame = f
	return f
end

local function PositionMapToggleButton()
	if not mapToggleBtn or not WorldMapScrollFrame then return end
	local botBar = _G.PathfinderMapBottomBar
	if botBar then
		mapToggleBtn:SetParent(botBar)
		mapToggleBtn:ClearAllPoints()
		mapToggleBtn:SetPoint("RIGHT", botBar, "RIGHT", -22, 0)
		mapToggleBtn:SetFrameStrata("FULLSCREEN_DIALOG")
		mapToggleBtn:SetFrameLevel(botBar:GetFrameLevel() + 6)
	else
		mapToggleBtn:SetParent(WorldMapScrollFrame)
		mapToggleBtn:ClearAllPoints()
		mapToggleBtn:SetPoint("BOTTOMRIGHT", WorldMapScrollFrame, "BOTTOMRIGHT", -6, 6)
		mapToggleBtn:SetFrameStrata("FULLSCREEN_DIALOG")
		mapToggleBtn:SetFrameLevel((WorldMapScrollFrame:GetFrameLevel() or 10) + 100)
	end

	if oreMenuFrame then
		local menuParent = botBar or WorldMapScrollFrame
		oreMenuFrame:SetParent(menuParent)
		oreMenuFrame:ClearAllPoints()
		if botBar then
			oreMenuFrame:SetPoint("BOTTOMRIGHT", botBar, "TOPRIGHT", -6, 4)
		else
			oreMenuFrame:SetPoint("BOTTOMRIGHT", mapToggleBtn, "TOPRIGHT", 0, 4)
		end
		oreMenuFrame:SetFrameStrata("FULLSCREEN_DIALOG")
		oreMenuFrame:SetFrameLevel((menuParent:GetFrameLevel() or 10) + 30)
		SyncOreMenuLevels()
	end
end

function PathfinderOreVeins:UpdateMapButton()
	if not mapToggleBtn then return end
	local cfg = GetConfig()
	local on = cfg and cfg.enabled
	if on then
		mapToggleBtn:SetBackdropBorderColor(0.28, 0.78, 0.48, 0.85)
		mapToggleBtn:SetBackdropColor(0.08, 0.24, 0.14, 0.52)
		if mapToggleBtn.dot then mapToggleBtn.dot:SetVertexColor(0.28, 0.94, 0.52, 1) end
		mapToggleBtn.icon:SetDesaturated(false)
		mapToggleBtn.icon:SetAlpha(1.0)
		if lastWorldPinCount > 0 then
			mapToggleBtn.lbl:SetText(format("Ores · %d", lastWorldPinCount))
		else
			mapToggleBtn.lbl:SetText("Ores")
		end
		mapToggleBtn.lbl:SetTextColor(0.92, 0.98, 0.94)
	else
		mapToggleBtn:SetBackdropBorderColor(0.20, 0.22, 0.28, 0.85)
		mapToggleBtn:SetBackdropColor(1, 1, 1, 0.04)
		if mapToggleBtn.dot then mapToggleBtn.dot:SetVertexColor(0.46, 0.50, 0.58, 1) end
		mapToggleBtn.icon:SetDesaturated(true)
		mapToggleBtn.icon:SetAlpha(0.55)
		mapToggleBtn.lbl:SetText("Ores")
		mapToggleBtn.lbl:SetTextColor(0.58, 0.62, 0.70)
	end
	local w = (mapToggleBtn.lbl:GetStringWidth() or 32) + 42
	if w < 82 then w = 82 end
	mapToggleBtn:SetWidth(w)
end

local function CreateMapToggleButton()
	if mapToggleBtn or not WorldMapScrollFrame then return end

	local parent = _G.PathfinderMapBottomBar or WorldMapScrollFrame
	local btn = CreateFrame("Button", "PathfinderOreToggleButton", parent)
	btn:SetSize(88, 22)
	btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	StyleObsidian(btn, 0.06, 0.07, 0.09, 0.95, 0.20, 0.22, 0.28)

	local dot = btn:CreateTexture(nil, "ARTWORK")
	dot:SetSize(5, 5)
	dot:SetPoint("LEFT", btn, "LEFT", 7, 0)
	dot:SetTexture("Interface\\Buttons\\WHITE8X8")
	btn.dot = dot

	local icon = btn:CreateTexture(nil, "ARTWORK")
	icon:SetSize(15, 15)
	icon:SetPoint("LEFT", dot, "RIGHT", 5, 0)
	icon:SetTexture(PICKAXE_ICON)
	icon:SetTexCoord(0, 1, 0, 1)
	btn.icon = icon

	local lbl = btn:CreateFontString(nil, "OVERLAY")
	lbl:SetFont(FONT_PATH, 11.5, "")
	lbl:SetShadowOffset(1, -1)
	lbl:SetShadowColor(0, 0, 0, 0.85)
	lbl:SetPoint("LEFT", icon, "RIGHT", 5, 0)
	lbl:SetText("Ores")
	btn.lbl = lbl

	btn:SetScript("OnClick", function(_, mouseBtn)
		local cfg = GetConfig()
		if not cfg then return end
		if mouseBtn == "RightButton" then
			cfg.enabled = not cfg.enabled
			print("|cff00ff00[Pathfinder Ore]|r Ore Veins: " .. (cfg.enabled and "|cff33ff66ON|r" or "|cffff5555OFF|r"))
			PathfinderOreVeins:RefreshAll(true)
		else
			local menu = CreateOreMenu()
			if menu then
				PositionMapToggleButton()
				if menu:IsShown() then
					menu:Hide()
				else
					menu:Show()
					PathfinderOreVeins:RefreshOreMenu()
				end
			end
		end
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
			GameTooltip:AddLine("Filter: |cffffd100" .. GetActiveFilterSummary(cfg) .. "|r", 0.85, 0.9, 1)
			GameTooltip:AddLine("Minimap: " .. (cfg.minimap and "|cff33ff66ON|r" or "|cffff5555OFF|r"), 0.85, 0.9, 1)
		end
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("Left-Click: Open / Close Ore Filter Menu", 0.4, 1, 0.5)
		GameTooltip:AddLine("Right-Click: Quick Toggle Ore Veins ON/OFF", 0.4, 0.85, 1)
		GameTooltip:Show()
	end)
	btn:SetScript("OnLeave", GameTooltip_Hide)

	mapToggleBtn = btn
	CreateOreMenu()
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
		print("|cff00ff00[Pathfinder Ore]|r Ore Veins: " .. (cfg.enabled and "|cff33ff66ON|r" or "|cffff5555OFF|r") .. " (" .. GetActiveFilterSummary(cfg) .. ")")
	elseif arg == "on" then
		cfg.enabled = true
		print("|cff00ff00[Pathfinder Ore]|r Ore Veins: |cff33ff66ON|r")
	elseif arg == "off" then
		cfg.enabled = false
		print("|cff00ff00[Pathfinder Ore]|r Ore Veins: |cffff5555OFF|r")
	elseif arg == "minimap" or arg == "mini" then
		cfg.minimap = not cfg.minimap
		print("|cff00ff00[Pathfinder Ore]|r Minimap Ore Veins: " .. (cfg.minimap and "|cff33ff66ON|r" or "|cffff5555OFF|r"))
	elseif arg == "fade" or arg == "rings" or arg == "icons" then
		cfg.miniStyle = arg
		cfg.minimap = true
		print("|cff00ff00[Pathfinder Ore]|r Minimap style set to: |cffffd100" .. arg .. "|r")
	elseif string.match(arg, "^alpha%s+%d+$") or string.match(arg, "^opacity%s+%d+$") then
		local pct = tonumber(string.match(arg, "(%d+)$"))
		if pct then
			pct = max(10, min(100, pct))
			cfg.miniAlpha = pct / 100
			cfg.minimap = true
			print("|cff00ff00[Pathfinder Ore]|r Minimap opacity set to: |cffffd100" .. pct .. "%|r")
		end
	elseif arg == "all" or arg == "wotlk" or arg == "tbc" or arg == "classic" or CAT_BY_KEY[arg] then
		ApplyLegacyFilterToSelected(cfg.selected, arg)
		cfg.enabled = true
		print("|cff00ff00[Pathfinder Ore]|r Filter set to: |cffffd100" .. GetActiveFilterSummary(cfg) .. "|r")
	else
		print("|cff00ff00[Pathfinder Ore]|r Usage (or click the |cffffd100Ores|r button on your World Map):")
		print("  |cffffff00/pf ore|r — Toggle Ore Veins ON/OFF")
		print("  |cffffff00/pf ore minimap|r — Toggle Minimap pins ON/OFF")
		print("  |cffffff00/pf ore all|wotlk|tbc|classic|r — Select expansion tier")
		print("  |cffffff00/pf ore titanium|saronite|cobalt|khorium|adamantite|feliron|thorium|darkiron|mithril|iron|tin|copper|r")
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
local function OnPeriodicUpdate(f, elapsed)
	if not (Questie and Questie.started) then
		initPoll = initPoll + elapsed
		if initPoll < 0.5 then return end
		initPoll = 0
		return
	end
	if initPoll ~= -1 then
		initPoll = -1
		CreateMapToggleButton()
		PathfinderOreVeins:RefreshAll(true)
		return
	end
	-- Lazy 2-second spatial minimap window update (only when Ore Veins + Minimap are ON outdoors)
	miniWatchdogAccum = miniWatchdogAccum + elapsed
	if miniWatchdogAccum < 2.0 then return end
	miniWatchdogAccum = 0
	local cfg = GetConfig()
	if cfg and cfg.enabled and cfg.minimap and not IsInInstance() then
		PathfinderOreVeins:RefreshMinimap(false)
	end
end

evFrame:SetScript("OnEvent", function(self, event)
	if event == "WORLD_MAP_UPDATE" then
		if WorldMapFrame and WorldMapFrame:IsShown() then
			CreateMapToggleButton()
			PathfinderOreVeins:RefreshWorldMap(false)
		end
	elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
		CreateMapToggleButton()
		if Questie and Questie.started then
			initPoll = -1
			PathfinderOreVeins:RefreshAll(true)
		else
			initPoll = 0
		end
		self:SetScript("OnUpdate", OnPeriodicUpdate)
	end
end)

if WorldMapFrame then
	WorldMapFrame:HookScript("OnShow", function()
		CreateMapToggleButton()
		PositionMapToggleButton()
		PathfinderOreVeins:RefreshWorldMap(false)
		PathfinderOreVeins:RefreshOreMenu()
	end)
	WorldMapFrame:HookScript("OnHide", function()
		if oreMenuFrame then
			oreMenuFrame:Hide()
		end
	end)
end

if WorldMapButton then
	WorldMapButton:HookScript("OnSizeChanged", function()
		if WorldMapFrame and WorldMapFrame:IsShown() then
			PositionMapToggleButton()
			RepositionWorldPins()
		end
	end)
end
