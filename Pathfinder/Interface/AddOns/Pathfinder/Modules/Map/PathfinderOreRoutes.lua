----------------------------------------------------------------------
-- PathfinderOreRoutes — Mathematically Optimal Closed Ore Farm Loops
-- WotLK 3.3.5a (Interface 30300, Lua 5.1) • Council of Nerds
--
-- Computed per Northrend zone using:
--   1) Weighted Find-Minerals Radar Disk Set-Cover + 2D Continuous CETSP
--      (Zul'Drak upgraded to Double-Bridge 4-Opt + R=95yd cliff-safe 100%
--       coverage + Prize-Collecting Turbo Max-Yield loop, +15.3% ore/min)
--   2) Multi-Start True-Yard TSP + Exhaustive 2-Opt & Or-Opt (0 crossings)
--   3) Smart Forward-Projection Auto-Advance (zero corner backtracking)
--   4) Live Session & Per-Lap Northrend Ores/Hr Telemetry
--
-- Renders cleanly on BOTH World Map (zoom-aware) and Minimap (live
-- scrolling + rotateMinimap aware) with 1-click infinite TomTom Arrow!
----------------------------------------------------------------------

local PathfinderOreRoutes = {}
_G.PathfinderOreRoutes = PathfinderOreRoutes

local floor, abs, sqrt, sin, cos = math.floor, math.abs, math.sqrt, math.sin, math.cos
local max, min = math.max, math.min
local format, lower = string.format, string.lower

local LINE_TEX = "Interface\\AddOns\\Pathfinder\\Icons\\line.tga"
local RING_TEX = "Interface\\AddOns\\Pathfinder\\Icons\\ore_ring.tga"

-- HBD-matched WotLK 3.3.5a Minimap diameters (in yards)
local MINIMAP_SIZE = {
	indoor  = { [0] = 300, [1] = 240, [2] = 180, [3] = 120, [4] = 80, [5] = 50 },
	outdoor = { [0] = 466 + 2/3, [1] = 400, [2] = 333 + 1/3, [3] = 266 + 2/3, [4] = 200, [5] = 133 + 1/3 },
}

-- Precomputed Optimal Closed Farming Loops for All 10 Northrend Zones
local NORTHREND_ROUTES = {
	[114] = { name = "Borean Tundra", zw = 5764.58, zh = 3843.75, ores = 105, covered = 94, pct = 89.5, yards = 14650, lapSec = 551, opm = 10.2, pts = { {25.04,22.04}, {30.44,20.55}, {33.71,25.94}, {37.44,22.83}, {41.48,16.42}, {42.15,16.02}, {44.44,20.15}, {55.58,11.72}, {61.93,13.64}, {62.32,18.21}, {66.73,30.05}, {72.91,19.11}, {74.88,16.44}, {78.88,21.04}, {92.81,33.53}, {90.75,40.33}, {87.16,44.55}, {84.25,43.79}, {80.49,42.54}, {76.5,30.69}, {74.38,29.84}, {73.35,34.12}, {71.71,41.25}, {72.21,44.91}, {71.58,45.17}, {67.95,46.45}, {66.6,43.96}, {64.57,40.02}, {49.81,34.43}, {41.46,40.23}, {49.32,45.99}, {52.03,53.13}, {57.07,54.92}, {58.48,58.64}, {58.46,60.24}, {53.1,71.75}, {49.58,62.29}, {47.19,61.64}, {42.47,65.69}, {38.54,71.69}, {30.05,54.67}, {24.26,33.9}, {27.45,30.28} } },
	[115] = { name = "Dragonblight", zw = 5608.33, zh = 3739.58, ores = 97, covered = 92, pct = 94.8, yards = 17213, lapSec = 647, opm = 8.5, pts = { {45.43,11.69}, {50.85,16.06}, {51.54,15.76}, {54.21,13.17}, {56.96,14.13}, {74.63,21.5}, {77.32,25.19}, {85.43,19.64}, {87.16,41.48}, {90.09,46.75}, {89.38,73.4}, {85.5,75.91}, {81.7,70.12}, {78.13,72.25}, {73.43,82.23}, {62.89,72.8}, {68.31,66.53}, {65.98,60.3}, {66.89,57.85}, {69.92,53.38}, {71.42,48.67}, {71.73,42.52}, {71.62,38.48}, {67.6,43.72}, {66.86,46.62}, {64.41,45.16}, {58.34,38.46}, {57.27,36.43}, {54.87,36.11}, {46.56,46.12}, {48.01,51.09}, {48.0,55.59}, {51.75,65.1}, {40.53,75.16}, {40.54,60.14}, {33.82,61.09}, {31.68,71.16}, {30.45,72.91}, {27.13,66.91}, {22.96,63.64}, {19.32,61.0}, {17.19,49.93}, {9.83,43.67}, {24.51,40.11}, {29.87,43.34}, {33.48,21.86} } },
	[116] = { name = "Grizzly Hills", zw = 5250.0, zh = 3500.0, ores = 60, covered = 57, pct = 95.0, yards = 10148, lapSec = 381, opm = 9.0, pts = { {23.54,30.12}, {26.06,37.59}, {37.16,39.48}, {43.8,46.48}, {49.47,47.36}, {52.38,39.05}, {51.15,38.81}, {50.82,37.11}, {52.61,22.8}, {54.31,22.28}, {64.11,19.76}, {66.3,23.84}, {70.18,22.62}, {68.53,37.97}, {73.35,37.51}, {74.65,40.54}, {77.14,55.97}, {63.36,62.71}, {61.19,62.41}, {57.23,60.28}, {45.32,60.71}, {41.07,66.4}, {31.11,55.06}, {29.58,53.03}, {29.58,50.88}, {25.26,52.39}, {13.4,60.32}, {12.02,46.8} } },
	[117] = { name = "Howling Fjord", zw = 6045.83, zh = 4031.25, ores = 114, covered = 108, pct = 94.7, yards = 16525, lapSec = 621, opm = 10.4, pts = { {29.11,6.37}, {37.34,9.29}, {38.36,16.33}, {44.07,11.82}, {54.26,16.88}, {62.2,22.3}, {69.7,11.97}, {71.13,13.43}, {70.4,27.81}, {75.23,36.67}, {77.25,45.95}, {74.59,58.33}, {73.94,59.87}, {75.09,65.29}, {72.7,70.03}, {62.0,80.0}, {58.18,77.43}, {49.08,73.0}, {45.73,62.93}, {35.82,75.16}, {34.12,77.06}, {30.7,62.76}, {28.45,55.4}, {33.43,52.06}, {37.04,53.02}, {45.42,53.44}, {56.08,59.28}, {65.75,62.39}, {65.91,60.69}, {63.36,55.25}, {63.79,52.05}, {63.8,47.88}, {63.46,37.24}, {59.25,37.42}, {50.69,33.29}, {48.6,35.14}, {37.94,28.38}, {28.06,25.03}, {26.27,28.58}, {22.46,24.53}, {22.37,22.85}, {23.24,15.91}, {26.78,13.86} } },
	[118] = { name = "Icecrown", zw = 6270.83, zh = 4181.25, ores = 353, covered = 338, pct = 95.8, yards = 20835, lapSec = 783, opm = 25.9, pts = { {37.72,28.15}, {38.91,35.05}, {41.74,35.45}, {43.37,38.73}, {41.35,43.07}, {45.69,47.71}, {47.53,53.72}, {48.58,57.35}, {50.31,42.39}, {49.24,36.9}, {48.02,35.37}, {45.2,27.72}, {48.77,28.16}, {52.7,25.82}, {54.37,24.14}, {57.86,25.73}, {70.76,18.01}, {67.64,30.43}, {68.25,34.5}, {70.35,37.74}, {75.01,40.58}, {76.36,41.61}, {77.09,64.68}, {79.45,64.29}, {83.22,69.64}, {77.39,70.38}, {76.39,76.09}, {71.86,69.77}, {69.81,69.94}, {67.62,70.45}, {66.96,65.45}, {71.53,63.19}, {73.47,57.41}, {72.71,52.92}, {70.93,45.67}, {67.49,45.73}, {63.26,36.5}, {62.4,32.79}, {59.96,32.22}, {57.52,34.0}, {57.99,35.86}, {56.99,44.35}, {58.07,45.95}, {61.83,51.75}, {63.98,56.37}, {61.86,64.16}, {59.11,72.02}, {57.71,72.85}, {56.45,78.44}, {55.39,88.3}, {51.51,86.04}, {48.96,83.19}, {37.73,89.73}, {42.36,72.94}, {51.46,68.5}, {52.77,62.21}, {37.85,64.44}, {33.61,69.54}, {31.96,69.17}, {30.4,61.95}, {30.54,59.43}, {31.06,58.82}, {38.32,55.76}, {39.86,52.17}, {39.62,49.51}, {36.63,49.9}, {35.32,47.79}, {36.72,42.01}, {31.54,40.39}, {32.71,34.87}, {35.5,30.76} } },
	[119] = { name = "Sholazar Basin", zw = 4356.25, zh = 2904.17, ores = 195, covered = 189, pct = 96.9, yards = 12222, lapSec = 459, opm = 24.7, pts = { {46.6,23.86}, {52.24,24.16}, {55.19,25.62}, {58.53,29.24}, {58.8,32.97}, {63.55,35.66}, {66.57,36.36}, {70.27,39.06}, {65.81,45.16}, {66.8,54.96}, {70.25,54.64}, {74.56,52.33}, {76.79,61.02}, {71.66,64.12}, {71.74,68.81}, {59.92,81.55}, {57.76,78.02}, {52.67,77.3}, {53.65,82.98}, {53.9,86.05}, {27.18,85.19}, {24.17,82.03}, {22.17,74.82}, {21.91,57.96}, {30.42,38.23}, {33.26,35.84}, {35.91,46.33}, {37.99,52.64}, {32.0,55.69}, {30.21,62.24}, {33.76,69.26}, {35.59,75.68}, {41.28,75.82}, {41.0,71.59}, {40.49,63.4}, {45.48,64.26}, {47.52,67.67}, {51.71,64.06}, {55.38,64.0}, {62.39,67.3}, {63.04,67.07}, {62.79,62.27}, {58.54,55.15}, {56.66,46.23}, {49.24,32.95}, {47.33,40.05}, {40.25,36.44} } },
	[120] = { name = "The Storm Peaks", zw = 7112.5, zh = 4741.65, ores = 155, covered = 148, pct = 95.5, yards = 15288, lapSec = 575, opm = 15.5, pts = { {29.74,42.03}, {35.18,43.76}, {38.69,50.71}, {38.76,54.25}, {41.18,61.84}, {42.58,64.99}, {44.16,67.26}, {44.86,59.49}, {43.77,33.86}, {48.2,34.98}, {59.07,44.01}, {60.99,42.96}, {66.99,42.93}, {71.55,53.22}, {72.72,56.39}, {76.85,64.23}, {79.26,70.95}, {70.18,62.46}, {66.44,59.61}, {64.39,59.44}, {64.63,61.79}, {64.84,64.61}, {59.78,63.42}, {58.03,59.8}, {43.54,75.64}, {47.33,86.48}, {39.49,88.06}, {35.05,86.67}, {32.1,84.02}, {39.2,76.56}, {40.22,74.88}, {35.89,68.63}, {30.97,66.03}, {29.58,65.9}, {25.79,67.34}, {24.2,63.08}, {27.09,59.83}, {26.39,50.59}, {31.66,49.96} } },
	[121] = { name = "Zul'Drak", zw = 4993.75, zh = 3329.17, ores = 104, covered = 104, pct = 100.0, yards = 11565, lapSec = 435, opm = 14.35, pts = { {33.7,40.01}, {41.12,42.81}, {44.26,48.82}, {48.63,42.58}, {58.2,36.98}, {70.8,30.67}, {71.31,28.92}, {77.82,25.49}, {78.97,26.86}, {73.25,49.55}, {61.6,55.96}, {56.21,47.54}, {50.85,67.57}, {58.58,76.38}, {59.6,81.58}, {52.33,76.13}, {45.4,75.56}, {44.28,81.32}, {39.46,82.85}, {28.79,73.71}, {23.35,69.53}, {19.28,73.69}, {12.54,75.7}, {13.97,55.32}, {22.82,56.43}, {22.85,63.35}, {35.39,70.12}, {36.84,67.55} } },
	[123] = { name = "Wintergrasp", zw = 2975.0, zh = 1983.34, ores = 98, covered = 95, pct = 96.9, yards = 7288, lapSec = 274, opm = 20.8, pts = { {35.84,17.68}, {41.54,24.12}, {49.17,32.78}, {54.2,30.9}, {57.06,24.8}, {60.82,20.67}, {69.7,25.0}, {67.8,40.19}, {73.29,44.64}, {80.21,44.13}, {76.79,57.87}, {83.59,69.07}, {86.01,75.96}, {76.92,82.82}, {61.01,82.07}, {64.44,55.21}, {52.85,54.93}, {49.71,48.5}, {42.63,53.82}, {21.15,63.3}, {10.29,63.81}, {11.16,54.15}, {15.8,42.98}, {30.93,45.27}, {29.89,20.68} } },
	[127] = { name = "Crystalsong Forest", zw = 2722.92, zh = 1814.58, ores = 8, covered = 8, pct = 100.0, yards = 3690, lapSec = 139, opm = 3.5, pts = { {27.31,21.18}, {90.02,59.71}, {40.91,29.54}, {32.25,24.22} } },
}


-- High-Yield Turbo Speed Loops (Max Ores/Min — skips low-density dead-end wings)
local TURBO_ROUTES = {
	[121] = { name = "Zul'Drak (Turbo)", zw = 4993.75, zh = 3329.17, ores = 104, covered = 88, pct = 84.6, yards = 8490, lapSec = 319, opm = 16.54, isTurbo = true, pts = { {33.7,40.01}, {41.12,42.81}, {44.26,48.82}, {48.61,42.59}, {56.75,37.01}, {53.54,54.25}, {57.65,57.27}, {59.77,60.26}, {58.26,74.46}, {57.81,78.32}, {55.82,77.39}, {50.47,68.73}, {46.91,75.06}, {44.22,81.41}, {37.91,82.25}, {28.91,73.65}, {23.59,71.69}, {19.33,73.66}, {12.62,75.84}, {15.35,65.47}, {17.5,59.36}, {20.63,57.71}, {23.05,56.81}, {22.87,63.36}, {35.39,70.12}, {36.84,67.55} } },
}

PathfinderOreRoutes.ROUTES = NORTHREND_ROUTES
PathfinderOreRoutes.TURBO_ROUTES = TURBO_ROUTES

-- Runtime state
local worldFrame     = nil
local worldLines     = {}
local worldStartMark = nil
local miniFrame      = nil
local miniLines      = {}
local lastWorldMapID = nil
local lastWorldTurbo = nil
local lastWorldW     = 0
local lastWorldH     = 0

-- Autopilot Infinite Loop Arrow state
local arrowActive    = false
local arrowMapID     = nil
local arrowIdx       = 1
local arrowUid       = nil
local arrowAccum     = 0
local miniAccum      = 0

-- Live Mining Output Telemetry (Session + Per-Lap Ores/Hr)
local NORTHREND_ORE_IDS = {
	[36909] = "Cobalt",
	[36912] = "Saronite",
	[36910] = "Titanium",
}
local SELF_LOOT_PREFIX = nil
local sessionStart = nil
local lapStart     = nil
local lapSteps     = 0
local lapsDone     = 0
local sessionOres  = 0
local lapOres      = 0
local sessionNodes = 0
local lapNodes     = 0
local oreCounts    = { [36909] = 0, [36912] = 0, [36910] = 0 }

local function NowTime()
	return (GetTime and GetTime()) or 0
end

local function FormatDur(sec)
	sec = max(0, floor((sec or 0) + 0.5))
	local h = floor(sec / 3600)
	local m = floor((sec % 3600) / 60)
	local s = sec % 60
	if h > 0 then
		return format("%dh %02dm %02ds", h, m, s)
	end
	return format("%dm %02ds", m, s)
end

local function ResetTelemetry(keepSession)
	local now = NowTime()
	lapStart = now
	lapSteps = 0
	lapOres  = 0
	lapNodes = 0
	if not keepSession then
		sessionStart = now
		lapsDone     = 0
		sessionOres  = 0
		sessionNodes = 0
		oreCounts[36909] = 0
		oreCounts[36912] = 0
		oreCounts[36910] = 0
	end
end

local function IsSelfLootMsg(msg)
	if type(msg) ~= "string" then return false end
	if not SELF_LOOT_PREFIX then
		local raw = _G.LOOT_ITEM_SELF
		if type(raw) == "string" then
			local p = raw:gsub("%%s.*", "")
			if #p >= 4 then SELF_LOOT_PREFIX = p end
		end
		if not SELF_LOOT_PREFIX then
			SELF_LOOT_PREFIX = "You receive loot:"
		end
	end
	if msg:sub(1, #SELF_LOOT_PREFIX) == SELF_LOOT_PREFIX then
		return true
	end
	if msg:sub(1, 17) == "You receive loot:" then
		return true
	end
	return false
end

local function GetConfig()
	if not (Questie and Questie.db and Questie.db.profile) then return nil end
	local cfg = Questie.db.profile.pfOreRoutes
	if type(cfg) ~= "table" then
		cfg = {
			enabled = true,   -- Show closed loop on World Map when in Northrend
			minimap = true,   -- Show live scrolling loop line on Minimap
			reverse = false,  -- false = CW, true = CCW
			turbo   = false,  -- false = 100% Full Zone, true = Turbo Max-Yield (where available)
		}
		Questie.db.profile.pfOreRoutes = cfg
	end
	if cfg.enabled == nil then cfg.enabled = true end
	if cfg.minimap == nil then cfg.minimap = true end
	if cfg.reverse == nil then cfg.reverse = false end
	if cfg.turbo   == nil then cfg.turbo   = false end
	return cfg
end

PathfinderOreRoutes.GetConfig = GetConfig

function PathfinderOreRoutes:HasTurboRoute(uiMapID)
	return uiMapID ~= nil and TURBO_ROUTES[uiMapID] ~= nil
end

function PathfinderOreRoutes:GetRouteForMap(uiMapID)
	if not uiMapID then return nil end
	local cfg = GetConfig()
	if cfg and cfg.turbo and TURBO_ROUTES[uiMapID] then
		return TURBO_ROUTES[uiMapID]
	end
	return NORTHREND_ROUTES[uiMapID]
end

function PathfinderOreRoutes:IsArrowActive()
	return arrowActive
end

function PathfinderOreRoutes:GetRouteSummary(uiMapID)
	local r = self:GetRouteForMap(uiMapID)
	if not r then return nil end
	local m = floor(r.lapSec / 60)
	local s = r.lapSec - m * 60
	local baseName = r.name:gsub(" %(Turbo%)", "")
	local tag
	if r.isTurbo then
		tag = "TURBO"
	elseif r.pct >= 99.9 then
		tag = "100%"
	else
		tag = format("%.0f%%", r.pct)
	end
	return format("%s · %s (%d/%d) · %dm%02ds · %.1f/m", baseName, tag, r.covered, r.ores, m, s, r.opm)
end

function PathfinderOreRoutes:GetLiveStats()
	if not sessionStart then return nil end
	local elapsed = max(1, NowTime() - sessionStart)
	local perHr = floor((sessionOres * 3600 / elapsed) + 0.5)
	return {
		active   = arrowActive,
		elapsed  = elapsed,
		laps     = lapsDone,
		ores     = sessionOres,
		nodes    = sessionNodes,
		perHr    = perHr,
		cobalt   = oreCounts[36909] or 0,
		saronite = oreCounts[36912] or 0,
		titanium = oreCounts[36910] or 0,
	}
end

function PathfinderOreRoutes:PrintStats()
	local st = self:GetLiveStats()
	if not st then
		print("|cff38bdf8[Pathfinder Route]|r No farming session yet — press |cff4ade80Arrow|r or mine an ore in Northrend to track live Ores/Hr.")
		return
	end
	local parts = {}
	if st.cobalt > 0   then parts[#parts + 1] = format("|cff60a5faCobalt %d|r", st.cobalt) end
	if st.saronite > 0 then parts[#parts + 1] = format("|cff34d399Saronite %d|r", st.saronite) end
	if st.titanium > 0 then parts[#parts + 1] = format("|cfffacc15Titanium %d|r", st.titanium) end
	local detail = (#parts > 0) and ("  [" .. table.concat(parts, " · ") .. "]") or ""
	print(format("|cff38bdf8[Pathfinder Route]|r Session %s · Laps: |cfffacc15%d|r · |cff4ade80%d ores|r (%d veins · ~|cfffacc15%d/hr|r)%s",
		FormatDur(st.elapsed), st.laps, st.ores, st.nodes, st.perHr, detail))
end

local function OnLootMessage(msg)
	if not IsSelfLootMsg(msg) then return end
	local itemId = tonumber(msg:match("|Hitem:(%d+):"))
	if not itemId or not NORTHREND_ORE_IDS[itemId] then return end
	local cfg = GetConfig()
	local tracking = arrowActive
	if not tracking and cfg and cfg.enabled and QuestieCompat and QuestieCompat.GetCurrentPlayerPosition then
		local curMap = QuestieCompat.GetCurrentPlayerPosition()
		if curMap and PathfinderOreRoutes:GetRouteForMap(curMap) then
			tracking = true
		end
	end
	if not tracking then return end
	if not sessionStart then
		ResetTelemetry(false)
	end
	local cnt = tonumber(msg:match("|h|r%s*x(%d+)")) or 1
	sessionOres = sessionOres + cnt
	lapOres = lapOres + cnt
	sessionNodes = sessionNodes + 1
	lapNodes = lapNodes + 1
	oreCounts[itemId] = (oreCounts[itemId] or 0) + cnt
end

-- Exact Affine 3.3.5a Line Renderer (uses horizontal Icons\line.tga) --
-- Draws a crisp segment from (x1,y1) to (x2,y2) in BOTTOMLEFT coords of canvas.
-- Because line.tga has 8/128 opaque height & transparent border pixels on all 4
-- edges, visible stroke thickness in pixels is texWidth * (8 / 128).
local function DrawSegment(tex, canvas, x1, y1, x2, y2, texWidth)
	local dx = x2 - x1
	local dy = y2 - y1
	local L = sqrt(dx * dx + dy * dy)
	if L < 1.0 then
		tex:Hide()
		return false
	end

	local cx = 0.5 * (x1 + x2)
	local cy = 0.5 * (y1 + y2)
	local c = dx / L
	local s = dy / L
	local W = texWidth or 44

	-- Bounding box half-extents of the rotated L x W quad
	local bw = 0.5 * (abs(L * c) + abs(W * s))
	local bh = 0.5 * (abs(L * s) + abs(W * c))
	if bw < 0.5 then bw = 0.5 end
	if bh < 0.5 then bh = 0.5 end

	-- Slight 0.984 u-inset maps segment endpoints cleanly to opaque pixels 1..126
	local invL = 0.984 / L
	local invW = 1.0 / W

	local ulx = 0.5 + (-bw * c + bh * s) * invL
	local uly = 0.5 - ( bw * s + bh * c) * invW
	local llx = 0.5 + (-bw * c - bh * s) * invL
	local lly = 0.5 - ( bw * s - bh * c) * invW
	local urx = 0.5 + ( bw * c + bh * s) * invL
	local ury = 0.5 - (-bw * s + bh * c) * invW
	local lrx = 0.5 + ( bw * c - bh * s) * invL
	local lry = 0.5 - (-bw * s - bh * c) * invW

	tex:ClearAllPoints()
	tex:SetTexCoord(ulx, uly, llx, lly, urx, ury, lrx, lry)
	tex:SetPoint("BOTTOMLEFT", canvas, "BOTTOMLEFT", cx - bw, cy - bh)
	tex:SetPoint("TOPRIGHT",   canvas, "BOTTOMLEFT", cx + bw, cy + bh)
	tex:Show()
	return true
end

-- Clip line segment (x1,y1)-(x2,y2) to rectangle [-halfW, halfW] x [-halfH, halfH]
-- (Liang-Barsky algorithm; also supports circle clip when isRound is true)
local function ClipSegmentToBox(x1, y1, x2, y2, hw, hh)
	local dx = x2 - x1
	local dy = y2 - y1
	local t0, t1 = 0.0, 1.0
	local function clip(p, q)
		if p == 0 then
			return q >= 0
		end
		local r = q / p
		if p < 0 then
			if r > t1 then return false end
			if r > t0 then t0 = r end
		else
			if r < t0 then return false end
			if r < t1 then t1 = r end
		end
		return true
	end
	if not clip(-dx, x1 + hw) then return nil end
	if not clip( dx, hw - x1) then return nil end
	if not clip(-dy, y1 + hh) then return nil end
	if not clip( dy, hh - y1) then return nil end
	return x1 + t0 * dx, y1 + t0 * dy, x1 + t1 * dx, y1 + t1 * dy
end

local function ClipSegmentToCircle(x1, y1, x2, y2, rad)
	local dx = x2 - x1
	local dy = y2 - y1
	local a = dx * dx + dy * dy
	if a < 1e-6 then return nil end
	local b = 2 * (x1 * dx + y1 * dy)
	local c = x1 * x1 + y1 * y1 - rad * rad
	local disc = b * b - 4 * a * c
	if disc <= 0 then return nil end
	local s = sqrt(disc)
	local t0 = max(0.0, (-b - s) / (2 * a))
	local t1 = min(1.0, (-b + s) / (2 * a))
	if t1 <= t0 then return nil end
	return x1 + t0 * dx, y1 + t0 * dy, x1 + t1 * dx, y1 + t1 * dy
end

local function IsMinimapSquare()
	if GetMinimapShape then
		local shape = GetMinimapShape()
		if shape == "SQUARE" then return true end
	end
	if _G.ElvUI then return true end
	return false
end

-- World Map Closed Loop Renderer ------------------------------------

local function EnsureWorldFrame()
	if worldFrame or not WorldMapButton then return worldFrame end
	local f = CreateFrame("Frame", "PathfinderOreRouteWorldFrame", WorldMapButton)
	f:SetAllPoints(WorldMapButton)
	f:EnableMouse(false)

	local mark = CreateFrame("Button", nil, f)
	mark:SetSize(18, 18)
	mark:EnableMouse(true)
	mark:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	local mt = mark:CreateTexture(nil, "OVERLAY")
	mt:SetAllPoints(mark)
	mt:SetTexture(RING_TEX)
	mt:SetVertexColor(0.98, 0.80, 0.22, 1.0)
	mark.tex = mt

	mark:SetScript("OnEnter", function(self)
		local r = self._route
		local tip = WorldMapTooltip or GameTooltip
		if not tip or not r then return end
		tip:SetOwner(self, "ANCHOR_RIGHT")
		tip:ClearLines()
		local badge = r.isTurbo and "|cfffacc15TURBO MAX-YIELD|r" or "|cff38bdf8FULL COVERAGE|r"
		tip:AddLine("|cfffacc15Pathfinder Ore Loop|r — " .. r.name .. "  " .. badge, 1, 1, 1)
		local m = floor(r.lapSec / 60)
		local s = r.lapSec - m * 60
		tip:AddLine(format("Coverage: |cff4ade80%d / %d ores (%.1f%%)|r inside cliff-safe 95yd radar", r.covered, r.ores, r.pct), 0.85, 0.90, 0.96)
		tip:AddLine(format("Loop Length: |cff38bdf8%d yds|r  (~%dm %02ds @ 280%% flying · %.1f nodes/min)", r.yards, m, s, r.opm), 0.85, 0.90, 0.96)
		tip:AddLine(format("Waypoints: %d closed loop (Start = End)", #r.pts), 0.72, 0.78, 0.86)
		local st = PathfinderOreRoutes:GetLiveStats()
		if st and (st.ores > 0 or st.active) then
			tip:AddLine(" ")
			tip:AddLine(format("Live Session (%s · Laps: %d): |cff4ade80%d ores|r (~|cfffacc15%d/hr|r)",
				FormatDur(st.elapsed), st.laps, st.ores, st.perHr), 0.92, 0.96, 1.0)
			if st.ores > 0 then
				tip:AddLine(format("  Cobalt: %d  ·  Saronite: %d  ·  Titanium: %d", st.cobalt, st.saronite, st.titanium), 0.78, 0.84, 0.92)
			end
		end
		tip:AddLine(" ")
		tip:AddLine("Left-Click: Start / Stop Infinite Loop Arrow", 0.35, 1.0, 0.55)
		tip:AddLine("Right-Click: Flip Loop Direction (CW / CCW)", 0.35, 0.85, 1.0)
		if self._mapID and PathfinderOreRoutes:HasTurboRoute(self._mapID) then
			tip:AddLine("Shift+Click: Toggle 100% Full <-> Turbo Max-Yield", 1.0, 0.82, 0.25)
		end
		tip:Show()
	end)
	mark:SetScript("OnLeave", function(self)
		if WorldMapTooltip and WorldMapTooltip:GetOwner() == self then WorldMapTooltip:Hide() end
		if GameTooltip and GameTooltip:GetOwner() == self then GameTooltip:Hide() end
	end)
	mark:SetScript("OnClick", function(_, btn)
		if IsShiftKeyDown and IsShiftKeyDown() then
			PathfinderOreRoutes:ToggleMode()
			return
		end
		if btn == "RightButton" then
			PathfinderOreRoutes:FlipDirection()
		else
			if arrowActive then
				PathfinderOreRoutes:StopLoopArrow()
			else
				local mapID = QuestieCompat and QuestieCompat.GetCurrentUiMapID and QuestieCompat.GetCurrentUiMapID()
				PathfinderOreRoutes:StartLoopArrow(mapID)
			end
		end
	end)
	mark:Hide()
	worldStartMark = mark

	worldFrame = f
	return f
end

local function HideWorldRoute()
	for i = 1, #worldLines do
		worldLines[i]:Hide()
	end
	if worldStartMark then worldStartMark:Hide() end
	lastWorldMapID = nil
	lastWorldTurbo = nil
end

function PathfinderOreRoutes:RefreshWorldMap(force)
	local cfg = GetConfig()
	if not cfg or not cfg.enabled then
		HideWorldRoute()
		return
	end
	if not WorldMapFrame or not WorldMapFrame:IsShown() or not WorldMapButton then
		return
	end
	local uiMapID = QuestieCompat and QuestieCompat.GetCurrentUiMapID and QuestieCompat.GetCurrentUiMapID()
	local route = self:GetRouteForMap(uiMapID)
	if not route then
		HideWorldRoute()
		return
	end

	local mapW = WorldMapButton:GetWidth() or 0
	local mapH = WorldMapButton:GetHeight() or 0
	if mapW <= 0 or mapH <= 0 then return end
	local isTurbo = route.isTurbo == true
	if not force and lastWorldMapID == uiMapID and lastWorldTurbo == isTurbo and abs(mapW - lastWorldW) < 1 and abs(mapH - lastWorldH) < 1 then
		return
	end

	local f = EnsureWorldFrame()
	if not f then return end
	f:SetParent(WorldMapButton)
	f:SetAllPoints(WorldMapButton)
	-- Layer cleanly right beneath Pathfinder Ore pins (which sit at WorldMapButton + 5)
	f:SetFrameLevel((WorldMapButton:GetFrameLevel() or 5) + 3)

	lastWorldMapID = uiMapID
	lastWorldTurbo = isTurbo
	lastWorldW, lastWorldH = mapW, mapH

	local pts = route.pts
	local n = #pts
	local lineW = max(36, floor(mapW * 0.046)) -- ~2.8-3.4px crisp line on World Map

	for i = 1, n do
		local tex = worldLines[i]
		if not tex then
			tex = f:CreateTexture(nil, "ARTWORK")
			tex:SetTexture(LINE_TEX)
			worldLines[i] = tex
		end
		local a = pts[i]
		local b = pts[(i % n) + 1]
		-- Convert Questie 0..100 TOPLEFT coords to BOTTOMLEFT pixel coords on WorldMapButton
		local x1 = (a[1] / 100) * mapW
		local y1 = (1 - a[2] / 100) * mapH
		local x2 = (b[1] / 100) * mapW
		local y2 = (1 - b[2] / 100) * mapH

		local isActiveLeg = false
		if arrowActive and arrowMapID == uiMapID then
			local prevIdx = cfg.reverse and ((arrowIdx % n) + 1) or (((arrowIdx - 2) % n) + 1)
			isActiveLeg = (cfg.reverse and i == arrowIdx) or (not cfg.reverse and i == prevIdx)
		end

		if isActiveLeg then
			if isTurbo then
				tex:SetVertexColor(0.22, 0.94, 1.00, 0.98)
			else
				tex:SetVertexColor(1.00, 0.82, 0.18, 0.96)
			end
			DrawSegment(tex, f, x1, y1, x2, y2, lineW * 1.25)
		else
			if isTurbo then
				tex:SetVertexColor(1.00, 0.74, 0.18, 0.82)
			else
				tex:SetVertexColor(0.20, 0.88, 1.00, 0.78)
			end
			DrawSegment(tex, f, x1, y1, x2, y2, lineW)
		end
	end
	for i = n + 1, #worldLines do
		worldLines[i]:Hide()
	end

	-- Position Start/End Loop Ring marker at Waypoint #1 (or active arrow target!)
	if worldStartMark and pts[1] then
		local mp = (arrowActive and arrowMapID == uiMapID and pts[arrowIdx]) or pts[1]
		worldStartMark._route = route
		worldStartMark._mapID = uiMapID
		if isTurbo then
			worldStartMark.tex:SetVertexColor(0.22, 0.94, 1.00, 1.0)
		else
			worldStartMark.tex:SetVertexColor(0.98, 0.80, 0.22, 1.0)
		end
		worldStartMark:ClearAllPoints()
		worldStartMark:SetPoint("CENTER", f, "TOPLEFT", (mp[1] / 100) * mapW, -(mp[2] / 100) * mapH)
		worldStartMark:SetFrameLevel(f:GetFrameLevel() + 4)
		worldStartMark:Show()
	end
end

-- Live Scrolling Minimap Route Renderer -----------------------------

local function EnsureMiniFrame()
	if miniFrame or not Minimap then return miniFrame end
	local f = CreateFrame("Frame", "PathfinderOreRouteMiniFrame", Minimap)
	f:SetAllPoints(Minimap)
	f:EnableMouse(false)
	f:SetFrameLevel((Minimap:GetFrameLevel() or 2) + 1)
	miniFrame = f
	return f
end

local function HideMiniRoute()
	for i = 1, #miniLines do
		miniLines[i]:Hide()
	end
end

function PathfinderOreRoutes:RefreshMinimap()
	local cfg = GetConfig()
	if not cfg or not cfg.enabled or not cfg.minimap or (IsInInstance and IsInInstance()) or not Minimap or not Minimap:IsVisible() then
		HideMiniRoute()
		return
	end
	if not (QuestieCompat and QuestieCompat.GetCurrentPlayerPosition) then
		HideMiniRoute()
		return
	end
	local uiMapID, px, py = QuestieCompat.GetCurrentPlayerPosition()
	local route = self:GetRouteForMap(uiMapID)
	if not route or not px or not py then
		HideMiniRoute()
		return
	end

	-- Normalize player coordinates to 0..100
	local px100 = (px <= 1) and (px * 100) or px
	local py100 = (py <= 1) and (py * 100) or py
	local pYardX = (px100 / 100) * route.zw
	local pYardY = (py100 / 100) * route.zh

	local f = EnsureMiniFrame()
	if not f then return end
	local mw = Minimap:GetWidth() or 140
	local mh = Minimap:GetHeight() or 140
	local halfW, halfH = mw * 0.5, mh * 0.5
	if halfW < 10 or halfH < 10 then return end

	local zoom = (Minimap.GetZoom and Minimap:GetZoom()) or 0
	local indoors = "outdoor"
	if GetCVar then
		local mz = tonumber(GetCVar("minimapZoom"))
		if mz and mz ~= zoom then indoors = "indoor" end
	end
	local diam = (MINIMAP_SIZE[indoors] and MINIMAP_SIZE[indoors][zoom]) or 333.33
	local radiusYds = diam * 0.5
	local pxPerYdX = halfW / radiusYds
	local pxPerYdY = halfH / radiusYds

	local rotate = GetCVar and (GetCVar("rotateMinimap") == "1")
	local facing = (rotate and GetPlayerFacing and GetPlayerFacing()) or 0
	local fCos, fSin = cos(facing), sin(facing)
	local square = IsMinimapSquare()
	local clipR = min(halfW, halfH) - 3

	local pts = route.pts
	local n = #pts
	local used = 0

	for i = 1, n do
		local a = pts[i]
		local b = pts[(i % n) + 1]
		-- Offset from player in yards (+X = East/Right, +Y = North/Up!)
		local ax = (a[1] / 100) * route.zw - pYardX
		local ay = pYardY - (a[2] / 100) * route.zh
		local bx = (b[1] / 100) * route.zw - pYardX
		local by = pYardY - (b[2] / 100) * route.zh

		-- Fast bounding-box reject before rotation/clip
		local maxR = radiusYds * 1.6
		if not ((ax > maxR and bx > maxR) or (ax < -maxR and bx < -maxR) or (ay > maxR and by > maxR) or (ay < -maxR and by < -maxR)) then
			if rotate and facing ~= 0 then
				local rx1 = ax * fCos - ay * fSin
				local ry1 = ax * fSin + ay * fCos
				local rx2 = bx * fCos - by * fSin
				local ry2 = bx * fSin + by * fCos
				ax, ay, bx, by = rx1, ry1, rx2, ry2
			end

			local sx1, sy1 = ax * pxPerYdX, ay * pxPerYdY
			local sx2, sy2 = bx * pxPerYdX, by * pxPerYdY

			local cx1, cy1, cx2, cy2
			if square then
				cx1, cy1, cx2, cy2 = ClipSegmentToBox(sx1, sy1, sx2, sy2, halfW - 2, halfH - 2)
			else
				cx1, cy1, cx2, cy2 = ClipSegmentToCircle(sx1, sy1, sx2, sy2, clipR)
			end

			if cx1 then
				used = used + 1
				local tex = miniLines[used]
				if not tex then
					tex = f:CreateTexture(nil, "ARTWORK")
					tex:SetTexture(LINE_TEX)
					miniLines[used] = tex
				end
				local isTurbo = route.isTurbo == true
				local isActiveLeg = false
				if arrowActive and arrowMapID == uiMapID then
					local prevIdx = cfg.reverse and ((arrowIdx % n) + 1) or (((arrowIdx - 2) % n) + 1)
					isActiveLeg = (cfg.reverse and i == arrowIdx) or (not cfg.reverse and i == prevIdx)
				end
				if isActiveLeg then
					if isTurbo then
						tex:SetVertexColor(0.22, 0.94, 1.00, 0.94)
					else
						tex:SetVertexColor(1.00, 0.82, 0.18, 0.90)
					end
				else
					if isTurbo then
						tex:SetVertexColor(1.00, 0.74, 0.18, 0.68)
					else
						tex:SetVertexColor(0.20, 0.88, 1.00, 0.65)
					end
				end
				DrawSegment(tex, f, halfW + cx1, halfH + cy1, halfW + cx2, halfH + cy2, 34)
			end
		end
	end

	for i = used + 1, #miniLines do
		miniLines[i]:Hide()
	end
end

-- Infinite Autopilot Loop Arrow (Built-in TomTom Integration) -------

local function ClearArrowWaypoint()
	if arrowUid and TomTom and TomTom.RemoveWaypoint then
		pcall(TomTom.RemoveWaypoint, TomTom, arrowUid)
	end
	arrowUid = nil
end

local function FindNearestIndex(route, px, py)
	if not route or not px or not py then return 1 end
	local px100 = (px <= 1) and (px * 100) or px
	local py100 = (py <= 1) and (py * 100) or py
	local pYx = (px100 / 100) * route.zw
	local pYy = (py100 / 100) * route.zh
	local bestIdx, bestD2 = 1, 1e18
	for i = 1, #route.pts do
		local dx = (route.pts[i][1] / 100) * route.zw - pYx
		local dy = (route.pts[i][2] / 100) * route.zh - pYy
		local d2 = dx * dx + dy * dy
		if d2 < bestD2 then bestD2 = d2; bestIdx = i end
	end
	return bestIdx
end

local function SetArrowToIndex(uiMapID, idx)
	local route = PathfinderOreRoutes:GetRouteForMap(uiMapID)
	if not route or not route.pts[idx] then return false end
	ClearArrowWaypoint()
	arrowMapID = uiMapID
	arrowIdx = idx
	local pt = route.pts[idx]
	local title = format("Ore Loop #%d/%d (%s)", idx, #route.pts, route.name)
	if QuestieCompat and QuestieCompat.TomTom_AddWaypoint then
		arrowUid = QuestieCompat.TomTom_AddWaypoint(title, uiMapID, pt[1], pt[2])
	end
	PathfinderOreRoutes:RefreshWorldMap(true)
	return true
end

function PathfinderOreRoutes:StartLoopArrow(overrideMapID)
	local uiMapID, px, py
	if QuestieCompat and QuestieCompat.GetCurrentPlayerPosition then
		uiMapID, px, py = QuestieCompat.GetCurrentPlayerPosition()
	end
	local targetMap = overrideMapID or uiMapID
	local route = self:GetRouteForMap(targetMap)
	if not route then
		print("|cff38bdf8[Pathfinder Route]|r Open a Northrend zone map (e.g. Zul'Drak, Sholazar, Icecrown) to start an Ore Loop.")
		return false
	end

	local cfg = GetConfig()
	if cfg then cfg.enabled = true end

	local bestIdx = 1
	if uiMapID == targetMap and px and py then
		bestIdx = FindNearestIndex(route, px, py)
	end

	ResetTelemetry(false)
	arrowActive = true
	SetArrowToIndex(targetMap, bestIdx)
	local dirTxt = (cfg and cfg.reverse) and "CCW" or "CW"
	local modeTxt = route.isTurbo and "|cfffacc15Turbo|r" or "|cff38bdf8100%|r"
	print(format("|cff38bdf8[Pathfinder Route]|r Started |cff4ade80%s|r [%s · %s · %d pts · %.1f%% ores · Starting at #%d].",
		route.name, modeTxt, dirTxt, #route.pts, route.pct, bestIdx))
	if PathfinderOreVeins and PathfinderOreVeins.RefreshOreMenu then
		PathfinderOreVeins:RefreshOreMenu()
	end
	return true
end

function PathfinderOreRoutes:StopLoopArrow()
	arrowActive = false
	arrowMapID = nil
	ClearArrowWaypoint()
	self:RefreshWorldMap(true)
	if PathfinderOreVeins and PathfinderOreVeins.RefreshOreMenu then
		PathfinderOreVeins:RefreshOreMenu()
	end
end

function PathfinderOreRoutes:ToggleMode(forceTurbo)
	local cfg = GetConfig()
	if not cfg then return end
	if forceTurbo ~= nil then
		cfg.turbo = (forceTurbo == true)
	else
		cfg.turbo = not cfg.turbo
	end

	local curMap, px, py
	if QuestieCompat and QuestieCompat.GetCurrentPlayerPosition then
		curMap, px, py = QuestieCompat.GetCurrentPlayerPosition()
	end
	local viewMap = (QuestieCompat and QuestieCompat.GetCurrentUiMapID and QuestieCompat.GetCurrentUiMapID()) or curMap

	if arrowActive and arrowMapID then
		local r = self:GetRouteForMap(arrowMapID)
		if r then
			local newIdx = (curMap == arrowMapID and px and py) and FindNearestIndex(r, px, py) or min(arrowIdx, #r.pts)
			ResetTelemetry(true)
			SetArrowToIndex(arrowMapID, newIdx)
		end
	end

	local r = self:GetRouteForMap(viewMap or 121)
	if cfg.turbo then
		if r and r.isTurbo then
			print(format("|cff38bdf8[Pathfinder Route]|r Mode: |cfffacc15Turbo Max-Yield|r — %s (%d/%d ores · %s · %.1f nodes/min)",
				r.name, r.covered, r.ores, FormatDur(r.lapSec), r.opm))
		else
			print("|cff38bdf8[Pathfinder Route]|r Mode: |cfffacc15Turbo Max-Yield|r (active in zones with Turbo loop, e.g. Zul'Drak)")
		end
	else
		if r then
			print(format("|cff38bdf8[Pathfinder Route]|r Mode: |cff38bdf8100%% Full Coverage|r — %s (%d/%d ores · %s · %.1f nodes/min)",
				r.name, r.covered, r.ores, FormatDur(r.lapSec), r.opm))
		else
			print("|cff38bdf8[Pathfinder Route]|r Mode: |cff38bdf8100%% Full Coverage|r")
		end
	end
	self:RefreshAll(true)
end

function PathfinderOreRoutes:FlipDirection()
	local cfg = GetConfig()
	if not cfg then return end
	cfg.reverse = not cfg.reverse
	print("|cff38bdf8[Pathfinder Route]|r Loop direction: |cfffacc15" .. (cfg.reverse and "Counter-Clockwise (CCW)" or "Clockwise (CW)") .. "|r")
	self:RefreshWorldMap(true)
	if PathfinderOreVeins and PathfinderOreVeins.RefreshOreMenu then
		PathfinderOreVeins:RefreshOreMenu()
	end
end

function PathfinderOreRoutes:CheckArrowAdvance()
	if not arrowActive or not arrowMapID then return false end
	local route = self:GetRouteForMap(arrowMapID)
	if not route then return false end
	if not (QuestieCompat and QuestieCompat.GetCurrentPlayerPosition) then return false end
	local uiMapID, px, py = QuestieCompat.GetCurrentPlayerPosition()
	if uiMapID ~= arrowMapID or not px or not py then return false end

	local pts = route.pts
	local n = #pts
	if n < 2 or not pts[arrowIdx] then return false end

	local cfg = GetConfig()
	local rev = cfg and cfg.reverse
	local prevIdx, nextIdx
	if rev then
		prevIdx = (arrowIdx % n) + 1
		nextIdx = (arrowIdx <= 1) and n or (arrowIdx - 1)
	else
		prevIdx = (arrowIdx <= 1) and n or (arrowIdx - 1)
		nextIdx = (arrowIdx % n) + 1
	end

	local px100 = (px <= 1) and (px * 100) or px
	local py100 = (py <= 1) and (py * 100) or py
	local pYx = (px100 / 100) * route.zw
	local pYy = (py100 / 100) * route.zh

	local ptA = pts[arrowIdx]
	local ptB = pts[nextIdx]
	local ptP = pts[prevIdx]

	local ax, ay = (ptA[1] / 100) * route.zw, (ptA[2] / 100) * route.zh
	local bx, by = (ptB[1] / 100) * route.zw, (ptB[2] / 100) * route.zh
	local prx, pry = (ptP[1] / 100) * route.zw, (ptP[2] / 100) * route.zh

	local dx, dy = ax - pYx, ay - pYy
	local d2 = dx * dx + dy * dy

	-- Adaptive arrival radius: 75 yds on normal legs, shrinks smoothly on short corner steps (min 45 yds)
	-- so two closely spaced corner waypoints never double-skip!
	local pLegX, pLegY = ax - prx, ay - pry
	local prevLegLen = sqrt(pLegX * pLegX + pLegY * pLegY)
	local hitR = min(75, max(45, 0.65 * prevLegLen))
	local shouldAdvance = (d2 <= hitR * hitR)

	-- Smart Forward-Projection Auto-Advance (Zero Corner Backtracking):
	-- If player swooped 75-145 yds off-corner to mine an ore and is already moving along
	-- the next leg A->B (strictly closer to A than prevPt, strictly closer to B than A is,
	-- and within 85 yds of leg A->B), advance immediately without dragging them backward!
	if not shouldAdvance and d2 <= 145 * 145 then
		local pdx, pdy = prx - pYx, pry - pYy
		local prevD2 = pdx * pdx + pdy * pdy
		local abx, aby = bx - ax, by - ay
		local ab2 = abx * abx + aby * aby
		if d2 < prevD2 and ab2 >= 120 * 120 then
			local t = ((pYx - ax) * abx + (pYy - ay) * aby) / ab2
			if t >= 0.15 and t <= 1.0 then
				local qx, qy = ax + t * abx, ay + t * aby
				local qdx, qdy = pYx - qx, pYy - qy
				local perp2 = qdx * qdx + qdy * qdy
				local bdx, bdy = pYx - bx, pYy - by
				local b2 = bdx * bdx + bdy * bdy
				if perp2 <= 85 * 85 and b2 < ab2 then
					shouldAdvance = true
				end
			end
		end
	end

	if shouldAdvance then
		lapSteps = lapSteps + 1
		if lapSteps >= n then
			lapsDone = lapsDone + 1
			local now = NowTime()
			local lapDur = max(1, now - (lapStart or now))
			local totDur = max(1, now - (sessionStart or now))
			local lapPerHr = floor((lapOres * 3600 / lapDur) + 0.5)
			local totPerHr = floor((sessionOres * 3600 / totDur) + 0.5)
			print(format("|cff38bdf8[Pathfinder Route]|r Lap |cfffacc15#%d|r (%s) — |cff4ade80%d ores|r (%d veins · ~|cfffacc15%d/hr|r)  |cff94a3b8[Session: %d ores · ~%d/hr]|r",
				lapsDone, FormatDur(lapDur), lapOres, lapNodes, lapPerHr, sessionOres, totPerHr))
			ResetTelemetry(true)
		end
		SetArrowToIndex(arrowMapID, nextIdx)
		return true
	end
	return false
end

function PathfinderOreRoutes:OnLootMessage(msg)
	OnLootMessage(msg)
end

function PathfinderOreRoutes:RefreshAll(force)
	self:RefreshWorldMap(force)
	self:RefreshMinimap()
	if PathfinderOreVeins and PathfinderOreVeins.RefreshOreMenu then
		PathfinderOreVeins:RefreshOreMenu()
	end
end

-- Slash Handler (/pf route ...) -------------------------------------

function PathfinderOreRoutes:HandleSlash(arg)
	local cfg = GetConfig()
	if not cfg then
		print("|cff38bdf8[Pathfinder Route]|r Database is still loading, try again in a moment.")
		return
	end
	arg = lower((arg or ""):gsub("^%s+", ""):gsub("%s+$", ""))
	if arg == "" then
		cfg.enabled = not cfg.enabled
		print("|cff38bdf8[Pathfinder Route]|r Northrend Ore Loops: " .. (cfg.enabled and "|cff4ade80ON|r" or "|cfff87171OFF|r"))
		self:RefreshAll(true)
	elseif arg == "on" then
		cfg.enabled = true
		print("|cff38bdf8[Pathfinder Route]|r Northrend Ore Loops: |cff4ade80ON|r")
		self:RefreshAll(true)
	elseif arg == "off" then
		cfg.enabled = false
		self:StopLoopArrow()
		print("|cff38bdf8[Pathfinder Route]|r Northrend Ore Loops: |cfff87171OFF|r")
		self:RefreshAll(true)
	elseif arg == "mini" or arg == "minimap" then
		cfg.minimap = not cfg.minimap
		print("|cff38bdf8[Pathfinder Route]|r Minimap Route Line: " .. (cfg.minimap and "|cff4ade80ON|r" or "|cfff87171OFF|r"))
		self:RefreshAll(true)
	elseif arg == "start" or arg == "arrow" or arg == "go" then
		self:StartLoopArrow()
	elseif arg == "stop" then
		self:StopLoopArrow()
		print("|cff38bdf8[Pathfinder Route]|r Loop Arrow stopped.")
	elseif arg == "flip" or arg == "reverse" then
		self:FlipDirection()
	elseif arg == "turbo" or arg == "max" then
		self:ToggleMode(true)
	elseif arg == "full" or arg == "100" or arg == "100%" then
		self:ToggleMode(false)
	elseif arg == "mode" then
		self:ToggleMode()
	elseif arg == "stats" or arg == "rate" or arg == "ores" then
		self:PrintStats()
	else
		print("|cff38bdf8[Pathfinder Route]|r Commands (Northrend Optimal Closed Ore Loops):")
		print("  |cffffff00/pf route|r — Toggle glowing farm loop on World Map & Minimap")
		print("  |cffffff00/pf route arrow|r — Start infinite auto-advancing TomTom loop arrow")
		print("  |cffffff00/pf route stop|r — Stop loop arrow")
		print("  |cffffff00/pf route turbo|r — Switch to Turbo Max-Yield loop (gold line, +15% ore/min)")
		print("  |cffffff00/pf route full|r — Switch to 100% Full-Zone coverage loop (cyan line)")
		print("  |cffffff00/pf route stats|r — Print live Session Ores/Hr & Cobalt/Saronite/Titanium count")
		print("  |cffffff00/pf route flip|r — Flip Clockwise <-> Counter-Clockwise")
		print("  |cffffff00/pf route mini|r — Toggle Minimap route line")
	end
end

-- Event & Lightweight Ticker Driver ---------------------------------

if CreateFrame then
	local drv = CreateFrame("Frame")
	drv:RegisterEvent("PLAYER_ENTERING_WORLD")
	drv:RegisterEvent("ZONE_CHANGED_NEW_AREA")
	drv:RegisterEvent("WORLD_MAP_UPDATE")
	drv:RegisterEvent("CHAT_MSG_LOOT")

	drv:SetScript("OnEvent", function(_, event, arg1)
		if event == "CHAT_MSG_LOOT" then
			OnLootMessage(arg1)
		elseif event == "WORLD_MAP_UPDATE" then
			if WorldMapFrame and WorldMapFrame:IsShown() then
				PathfinderOreRoutes:RefreshWorldMap(false)
			end
		elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
			PathfinderOreRoutes:RefreshAll(true)
		end
	end)

	drv:SetScript("OnUpdate", function(_, elapsed)
		miniAccum = miniAccum + elapsed
		if miniAccum >= 0.05 then
			miniAccum = 0
			local cfg = GetConfig()
			if cfg and cfg.enabled and cfg.minimap then
				PathfinderOreRoutes:RefreshMinimap()
			else
				HideMiniRoute()
			end
		end
		if arrowActive then
			arrowAccum = arrowAccum + elapsed
			if arrowAccum >= 0.35 then
				arrowAccum = 0
				PathfinderOreRoutes:CheckArrowAdvance()
			end
		end
	end)
end

if WorldMapFrame then
	WorldMapFrame:HookScript("OnShow", function()
		PathfinderOreRoutes:RefreshWorldMap(true)
	end)
end

if WorldMapButton then
	WorldMapButton:HookScript("OnSizeChanged", function()
		if WorldMapFrame and WorldMapFrame:IsShown() then
			PathfinderOreRoutes:RefreshWorldMap(true)
		end
	end)
end
