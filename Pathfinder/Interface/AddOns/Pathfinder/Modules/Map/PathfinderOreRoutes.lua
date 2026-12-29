----------------------------------------------------------------------
-- PathfinderOreRoutes — Optimal Northrend Closed Ore Farm Loops v2
-- WotLK 3.3.5a (Interface 30300, Lua 5.1) • Council of Nerds
--
-- Three Player-Selectable Modes (Zero Edge Crossings, 3D Cliff-Safe):
--   1) Full (Cyan)  — True 100.0% open-air coverage (R=94yd post-rounding)
--      eliminating solo TrinityCore pool-lock & 97 indoor cave/phase traps!
--   2) Turbo (Gold) — Single-zone high-density open-air speed loops
--      skipping slow cliffs & caves (up to +49% faster nodes/min!)
--   3) Twin (Green) — Seamless Cross-Zone Super-Loops (Sholazar+Wintergrasp
--      w/ automatic WG battle auto-bypass, and Icecrown+Sholazar Zero-Cave)
--
-- Features Smart Forward-Projection Auto-Advance, Live Per-Lap Ores/Hr
-- Telemetry, World Map clipping, and seamless cross-zone Minimap scrolling.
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

-- Exact Northrend World-Space Coordinate Rects (from UiMapData.lua)
local ZONE_RECT = {
	[114] = { zw = 5764.58, zh = 3843.75, left = 8570.83, top = 4897.92 },
	[115] = { zw = 5608.33, zh = 3739.58, left = 3627.08, top = 5575.00 },
	[116] = { zw = 5250.00, zh = 3500.00, left = -1110.42, top = 5516.67 },
	[117] = { zw = 6045.83, zh = 4031.25, left = -1397.92, top = 3116.67 },
	[118] = { zw = 6270.83, zh = 4181.25, left = 5443.75, top = 9427.08 },
	[119] = { zw = 4356.25, zh = 2904.17, left = 6929.17, top = 7287.50 },
	[120] = { zw = 7112.50, zh = 4741.65, left = 1841.67, top = 10197.90 },
	[121] = { zw = 4993.75, zh = 3329.17, left = -600.00, top = 7668.75 },
	[123] = { zw = 2975.00, zh = 1983.34, left = 4329.17, top = 5716.67 },
	[127] = { zw = 2722.92, zh = 1814.58, left = 1443.75, top = 6502.08 },
}

-- 1) True 100.0% Open-Air Cliff-Safe Loops (R=94yd post-rounding, 0 crossings, 0 indoor caves)
local NORTHREND_ROUTES = {
	[114] = { name = "Borean Tundra", mapID = 114, mode = "full", zw = 5764.58, zh = 3843.75, ores = 106, cavesCut = 0, covered = 106, pct = 100.0, yards = 15766, lapSec = 593, opm = 10.73, pts = { {24.43,23.32}, {29.7,19.85}, {30.16,28.12}, {36.94,23.96}, {38.24,26.64}, {41.42,40.37}, {49.95,43.8}, {50.83,42.44}, {51.93,35.61}, {42.27,15.37}, {45.7,14.76}, {49.83,14.33}, {55.57,11.66}, {58.63,11.6}, {62.05,14.29}, {60.29,24.25}, {61.6,35.88}, {64.48,36.06}, {65.21,32.7}, {74.42,16.06}, {78.23,20.57}, {92.94,33.5}, {89.91,41.73}, {86.98,44.96}, {80.17,42.61}, {78.2,30.17}, {74.28,29.7}, {72.32,37.61}, {72.38,44.26}, {69.09,46.36}, {65.37,47.38}, {61.71,51.68}, {57.62,55.74}, {58.27,61.6}, {53.65,71.91}, {49.46,53.57}, {42.14,69.84}, {38.29,70.12}, {31.11,58.2}, {26.86,45.8}, {24.34,34.4}, {22.47,29.45} } },
	[115] = { name = "Dragonblight", mapID = 115, mode = "full", zw = 5608.33, zh = 3739.58, ores = 97, cavesCut = 0, covered = 97, pct = 100.0, yards = 18252, lapSec = 686, opm = 8.48, pts = { {9.66,44.08}, {24.85,40.03}, {29.83,46.75}, {33.23,57.79}, {42.15,60.71}, {48.2,50.59}, {47.06,47.02}, {46.2,45.64}, {33.68,20.76}, {45.35,11.41}, {47.47,13.31}, {51.73,15.97}, {54.92,12.11}, {59.83,16.53}, {56.36,34.7}, {55.25,35.36}, {63.7,45.17}, {65.6,44.86}, {66.35,50.04}, {65.9,62.23}, {68.79,65.17}, {72.09,45.46}, {71.24,31.71}, {71.59,21.67}, {75.08,21.49}, {77.05,25.26}, {85.73,19.75}, {87.02,41.41}, {87.22,43.65}, {90.41,47.52}, {89.3,73.91}, {85.24,76.03}, {80.78,70.3}, {73.59,80.21}, {71.98,80.72}, {66.25,78.05}, {63.85,73.38}, {59.36,68.99}, {55.09,66.46}, {39.12,74.4}, {34.72,74.14}, {30.58,73.13}, {24.22,64.31}, {18.86,60.14}, {17.78,56.24}, {17.23,49.52} } },
	[116] = { name = "Grizzly Hills", mapID = 116, mode = "full", zw = 5250.0, zh = 3500.0, ores = 60, cavesCut = 0, covered = 60, pct = 100.0, yards = 10746, lapSec = 404, opm = 8.91, pts = { {22.66,29.95}, {26.27,38.06}, {37.68,39.74}, {43.39,46.39}, {48.83,47.62}, {52.31,46.14}, {53.39,42.2}, {50.7,37.4}, {51.69,20.8}, {54.07,22.34}, {59.25,20.77}, {64.87,19.84}, {70.18,15.54}, {70.15,20.37}, {67.5,26.88}, {68.51,30.81}, {68.04,37.18}, {74.07,37.31}, {77.64,55.46}, {62.9,63.87}, {57.05,59.95}, {45.68,60.06}, {40.65,66.61}, {31.1,55.5}, {29.57,50.58}, {24.92,52.31}, {13.3,60.53}, {11.66,47.16}, {13.49,45.77}, {18.17,37.18} } },
	[117] = { name = "Howling Fjord", mapID = 117, mode = "full", zw = 6045.83, zh = 4031.25, ores = 115, cavesCut = 0, covered = 115, pct = 100.0, yards = 17244, lapSec = 648, opm = 10.64, pts = { {28.76,6.66}, {37.31,8.97}, {39.24,17.13}, {44.31,11.39}, {54.59,16.87}, {59.66,23.82}, {62.59,21.92}, {69.3,11.87}, {71.26,13.35}, {71.12,20.44}, {70.28,27.98}, {75.34,36.62}, {76.56,39.11}, {77.37,46.04}, {75.81,54.79}, {73.89,61.12}, {75.49,66.34}, {71.11,71.15}, {61.66,80.34}, {57.83,76.88}, {47.52,72.16}, {45.56,62.63}, {34.27,77.43}, {31.49,65.02}, {28.53,54.7}, {33.91,51.88}, {38.05,53.28}, {45.42,53.08}, {50.11,56.02}, {51.93,57.42}, {56.47,59.68}, {65.54,62.59}, {68.2,58.33}, {65.25,55.18}, {62.81,54.75}, {63.68,39.65}, {56.5,36.38}, {50.69,33.09}, {48.04,35.37}, {43.38,32.28}, {38.98,28.82}, {27.05,28.89}, {26.37,22.98}, {22.15,24.83}, {20.38,22.93}, {23.67,15.27}, {27.24,13.69}, {29.2,10.53} } },
	[118] = { name = "Icecrown", mapID = 118, mode = "full", zw = 6270.83, zh = 4181.25, ores = 320, cavesCut = 65, covered = 320, pct = 100.0, yards = 20397, lapSec = 767, opm = 25.04, pts = { {35.66,28.24}, {37.96,28.17}, {39.48,41.28}, {37.45,42.45}, {37.58,55.68}, {41.17,62.3}, {52.65,61.46}, {48.9,57.15}, {49.47,50.99}, {46.74,48.59}, {46.53,55.16}, {40.46,49.51}, {42.36,44.85}, {43.41,38.7}, {42.34,34.48}, {44.49,29.13}, {47.65,31.14}, {47.86,35.35}, {49.58,37.22}, {50.8,45.09}, {56.97,44.59}, {58.47,40.33}, {63.47,40.33}, {62.33,32.38}, {57.42,34.19}, {58.17,30.89}, {57.43,28.63}, {54.77,26.32}, {54.75,23.56}, {61.76,21.5}, {70.88,18.11}, {67.47,30.69}, {66.97,46.12}, {63.58,49.0}, {64.74,59.22}, {67.05,63.9}, {75.05,60.39}, {70.06,39.52}, {74.27,39.58}, {76.52,42.01}, {78.83,59.3}, {75.93,76.32}, {70.95,69.64}, {68.41,71.1}, {63.75,66.61}, {59.76,71.79}, {57.31,72.92}, {54.93,75.74}, {51.82,71.65}, {41.88,73.56}, {36.62,88.86}, {34.02,71.43}, {32.24,69.74}, {30.69,65.36}, {30.13,60.68}, {31.58,59.15}, {32.28,48.73}, {31.6,41.29}, {31.82,37.82}, {33.89,30.88} } },
	[119] = { name = "Sholazar Basin", mapID = 119, mode = "full", zw = 4356.25, zh = 2904.17, ores = 195, cavesCut = 0, covered = 195, pct = 100.0, yards = 12344, lapSec = 464, opm = 25.21, pts = { {34.64,33.48}, {40.97,36.85}, {36.05,39.92}, {35.58,45.97}, {36.68,48.57}, {37.86,51.08}, {35.08,54.56}, {31.24,56.26}, {29.91,61.79}, {34.18,69.68}, {35.68,75.95}, {41.61,75.25}, {40.65,69.6}, {41.84,65.87}, {45.15,63.81}, {48.5,67.77}, {51.97,63.73}, {54.31,63.58}, {56.76,63.9}, {61.37,68.3}, {63.05,63.46}, {58.36,55.25}, {56.42,45.36}, {49.62,41.36}, {51.31,37.02}, {46.14,23.86}, {55.76,24.27}, {60.87,34.5}, {66.87,36.16}, {68.24,39.08}, {65.69,44.49}, {66.64,55.34}, {72.69,54.62}, {76.58,53.24}, {76.94,60.07}, {72.73,62.66}, {71.91,69.09}, {63.26,77.24}, {61.93,82.26}, {57.99,85.8}, {55.12,85.72}, {57.58,77.24}, {50.02,78.98}, {49.25,87.28}, {43.9,88.21}, {23.72,82.72}, {23.03,80.03}, {20.77,57.65} } },
	[120] = { name = "The Storm Peaks", mapID = 120, mode = "full", zw = 7112.5, zh = 4741.65, ores = 119, cavesCut = 37, covered = 119, pct = 100.0, yards = 14857, lapSec = 559, opm = 12.78, pts = { {29.41,42.12}, {34.86,42.92}, {34.36,49.89}, {41.86,64.45}, {45.03,59.0}, {43.98,55.52}, {41.37,49.97}, {42.55,42.23}, {43.39,34.37}, {48.28,34.58}, {48.87,35.42}, {59.56,44.04}, {60.74,42.75}, {62.19,44.7}, {67.31,43.06}, {71.64,53.11}, {73.4,58.07}, {75.77,61.04}, {79.33,71.02}, {67.37,59.01}, {64.66,63.9}, {63.43,60.64}, {59.04,60.12}, {58.1,64.07}, {49.02,70.12}, {45.58,72.08}, {44.17,72.0}, {47.41,86.64}, {36.79,88.45}, {31.99,83.82}, {37.0,79.48}, {35.72,70.83}, {35.88,67.58}, {29.16,65.81}, {26.32,67.47}, {24.06,64.06}, {27.02,60.23}, {28.45,52.33}, {26.51,49.48}, {29.18,45.75} } },
	[121] = { name = "Zul'Drak", mapID = 121, mode = "full", zw = 4993.75, zh = 3329.17, ores = 104, cavesCut = 0, covered = 104, pct = 100.0, yards = 11457, lapSec = 431, opm = 14.49, pts = { {13.89,55.32}, {23.04,56.75}, {23.79,62.81}, {31.11,64.73}, {37.29,66.03}, {33.25,41.07}, {42.16,44.28}, {42.83,45.93}, {44.38,48.74}, {49.14,41.86}, {70.61,30.98}, {71.21,28.97}, {77.67,25.46}, {79.07,27.07}, {73.96,48.42}, {56.21,47.5}, {54.18,54.99}, {59.52,58.35}, {59.34,81.76}, {56.16,77.92}, {53.14,72.94}, {50.38,68.83}, {46.59,75.72}, {44.49,80.74}, {39.33,83.7}, {34.89,75.65}, {31.91,74.34}, {29.88,70.18}, {20.32,71.99}, {17.95,75.35}, {12.57,75.8} } },
	[123] = { name = "Wintergrasp", mapID = 123, mode = "full", zw = 2975.0, zh = 1983.34, ores = 98, cavesCut = 0, covered = 98, pct = 100.0, yards = 7355, lapSec = 276, opm = 21.27, pts = { {29.66,22.65}, {35.93,17.15}, {49.88,33.28}, {60.57,20.4}, {69.8,24.56}, {67.44,39.79}, {74.33,45.58}, {80.69,45.18}, {76.32,58.8}, {80.36,64.05}, {83.98,68.52}, {83.47,73.65}, {75.68,83.81}, {61.53,83.69}, {64.91,77.01}, {66.06,56.15}, {52.53,55.03}, {49.21,48.15}, {40.94,55.67}, {33.7,51.68}, {28.76,56.32}, {20.82,63.86}, {7.67,62.14}, {15.76,42.5}, {21.98,43.57}, {28.46,42.89} } },
	[127] = { name = "Crystalsong Forest", mapID = 127, mode = "full", zw = 2722.92, zh = 1814.58, ores = 8, cavesCut = 0, covered = 8, pct = 100.0, yards = 3717, lapSec = 140, opm = 3.43, pts = { {27.14,20.86}, {60.32,41.24}, {90.31,59.66} } },
}

-- 2) Single-Zone Turbo Max-Yield Open-Air Loops (0 crossings, 0 indoor caves)
local TURBO_ROUTES = {
	[114] = { name = "Borean Tundra (Turbo)", mapID = 114, mode = "turbo", zw = 5764.58, zh = 3843.75, ores = 106, cavesCut = 0, covered = 76, pct = 71.7, yards = 10329, lapSec = 388, opm = 11.74, gainPct = 9.4, isTurbo = true, pts = { {48.92,15.08}, {56.15,11.32}, {59.91,12.61}, {62.01,14.28}, {60.16,25.06}, {61.93,36.25}, {64.53,36.0}, {68.96,26.52}, {72.28,25.88}, {73.07,18.36}, {74.89,16.23}, {80.11,26.22}, {93.0,33.82}, {89.26,43.33}, {80.82,43.96}, {77.04,31.68}, {72.29,38.01}, {72.35,45.25}, {64.36,47.7}, {61.72,51.66}, {57.6,56.01}, {58.34,61.05}, {53.64,71.9}, {49.94,62.32}, {47.86,61.05}, {47.4,59.88}, {49.83,54.91}, {50.25,46.7}, {51.93,35.61}, {49.64,25.77} } },
	[115] = { name = "Dragonblight (Turbo)", mapID = 115, mode = "turbo", zw = 5608.33, zh = 3739.58, ores = 97, cavesCut = 0, covered = 88, pct = 90.7, yards = 14976, lapSec = 563, opm = 9.38, gainPct = 10.6, isTurbo = true, pts = { {9.65,44.16}, {17.91,46.66}, {21.62,44.43}, {31.97,57.05}, {41.2,61.23}, {48.16,51.13}, {46.54,47.61}, {55.27,39.83}, {56.51,36.86}, {56.69,35.15}, {55.25,32.08}, {49.79,16.41}, {47.81,13.91}, {47.37,10.82}, {52.24,12.46}, {53.49,15.72}, {57.68,14.04}, {71.62,20.06}, {80.56,22.76}, {71.2,32.74}, {71.93,43.6}, {71.16,52.84}, {66.05,44.94}, {65.37,47.89}, {65.67,55.11}, {65.95,61.29}, {67.2,63.56}, {81.03,71.75}, {83.41,77.4}, {78.69,77.87}, {74.32,78.94}, {72.36,80.89}, {66.26,78.04}, {64.31,73.86}, {56.09,65.82}, {39.06,74.4}, {31.09,73.33}, {24.85,64.87}, {18.94,60.28}, {15.41,53.82} } },
	[116] = { name = "Grizzly Hills (Turbo)", mapID = 116, mode = "turbo", zw = 5250.0, zh = 3500.0, ores = 60, cavesCut = 0, covered = 36, pct = 60.0, yards = 6159, lapSec = 232, opm = 9.33, gainPct = 4.7, isTurbo = true, pts = { {52.83,19.05}, {64.88,19.83}, {70.18,15.55}, {70.15,20.37}, {67.51,26.87}, {68.5,30.81}, {67.95,37.04}, {74.08,37.35}, {77.59,55.52}, {62.84,63.85}, {57.3,60.07}, {45.81,61.76}, {48.69,50.05}, {52.92,43.96}, {52.69,40.92}, {50.69,37.36}, {51.82,27.58}, {52.72,24.4} } },
	[117] = { name = "Howling Fjord (Turbo)", mapID = 117, mode = "turbo", zw = 6045.83, zh = 4031.25, ores = 115, cavesCut = 0, covered = 100, pct = 87.0, yards = 13715, lapSec = 516, opm = 11.64, gainPct = 9.4, isTurbo = true, pts = { {28.21,7.13}, {31.07,8.98}, {37.37,9.06}, {38.62,16.6}, {43.78,11.77}, {54.45,16.74}, {60.0,23.87}, {68.59,25.85}, {70.48,26.84}, {72.02,30.91}, {75.21,36.02}, {77.37,46.24}, {74.99,57.61}, {73.91,60.77}, {75.22,64.67}, {73.64,68.5}, {67.1,75.15}, {61.83,80.27}, {59.01,77.86}, {57.8,76.9}, {48.57,72.66}, {47.01,70.17}, {46.09,53.74}, {46.63,53.24}, {51.86,57.46}, {59.78,61.25}, {65.26,62.66}, {68.21,58.38}, {62.99,54.94}, {63.51,53.33}, {64.12,51.51}, {63.69,39.8}, {57.75,36.9}, {51.13,33.01}, {47.62,35.6}, {41.43,30.88}, {39.49,29.0}, {27.57,29.35}, {26.52,23.72}, {26.3,23.0}, {22.14,24.82}, {20.38,22.77}, {23.41,15.56}, {26.79,14.1} } },
	[118] = { name = "Icecrown (Turbo)", mapID = 118, mode = "turbo", zw = 6270.83, zh = 4181.25, ores = 320, cavesCut = 65, covered = 243, pct = 75.9, yards = 10364, lapSec = 390, opm = 37.42, gainPct = 49.4, isTurbo = true, pts = { {38.71,35.76}, {40.87,35.11}, {44.24,37.87}, {47.87,34.39}, {54.81,25.93}, {55.95,24.67}, {57.89,27.43}, {62.94,31.71}, {66.02,30.28}, {72.39,43.87}, {75.5,46.77}, {77.27,52.45}, {72.04,68.76}, {68.11,70.83}, {66.49,65.92}, {64.66,62.88}, {64.11,57.85}, {63.1,51.57}, {63.6,48.94}, {67.01,45.48}, {62.88,37.38}, {57.49,34.15}, {58.13,41.46}, {56.98,44.56}, {51.84,46.71}, {51.02,47.76}, {49.74,54.09}, {50.6,61.79}, {47.67,61.52}, {46.5,49.47}, {45.51,46.86}, {41.33,43.67}, {40.2,50.86}, {39.41,55.73}, {37.74,55.55}, {37.27,49.65}, {37.17,43.1}, {38.44,42.3} } },
	[119] = { name = "Sholazar Basin (Turbo)", mapID = 119, mode = "turbo", zw = 4356.25, zh = 2904.17, ores = 195, cavesCut = 0, covered = 165, pct = 84.6, yards = 10088, lapSec = 379, opm = 26.10, gainPct = 3.5, isTurbo = true, pts = { {34.37,35.12}, {39.25,35.38}, {35.62,46.28}, {37.88,51.06}, {35.33,54.25}, {32.24,54.56}, {32.53,58.48}, {36.75,67.81}, {39.41,71.87}, {41.39,73.63}, {46.34,69.59}, {46.98,63.67}, {53.31,63.84}, {57.29,64.9}, {58.69,52.53}, {51.13,42.53}, {53.57,41.57}, {56.91,40.74}, {59.89,32.78}, {64.41,35.25}, {66.65,55.32}, {75.84,53.48}, {77.02,54.6}, {77.27,59.58}, {63.28,63.02}, {62.11,70.0}, {61.54,76.77}, {59.42,78.95}, {57.83,85.9}, {56.48,85.75}, {53.85,79.2}, {52.3,78.36}, {51.6,85.88}, {37.67,85.12}, {34.92,82.17}, {24.55,82.86}, {22.74,79.65}, {21.95,58.11}, {28.14,42.24}, {32.44,38.18} } },
	[120] = { name = "The Storm Peaks (Turbo)", mapID = 120, mode = "turbo", zw = 7112.5, zh = 4741.65, ores = 119, cavesCut = 37, covered = 85, pct = 71.4, yards = 9145, lapSec = 344, opm = 14.83, gainPct = 16.1, isTurbo = true, pts = { {29.64,41.94}, {31.51,41.68}, {40.88,39.31}, {43.44,34.26}, {48.27,34.62}, {49.13,35.75}, {59.19,44.12}, {60.67,42.73}, {62.29,44.75}, {67.3,43.05}, {71.75,53.42}, {72.83,56.49}, {67.06,59.33}, {64.59,63.86}, {63.64,60.86}, {59.29,60.06}, {59.0,60.21}, {58.12,64.01}, {48.43,70.6}, {45.92,71.69}, {37.19,69.53}, {35.41,69.88}, {35.58,67.75}, {29.28,65.81}, {26.27,67.45}, {24.09,63.86}, {27.11,60.03}, {28.46,52.38}, {26.5,49.65}, {29.01,46.13} } },
	[121] = { name = "Zul'Drak (Turbo)", mapID = 121, mode = "turbo", zw = 4993.75, zh = 3329.17, ores = 104, cavesCut = 0, covered = 88, pct = 84.6, yards = 8390, lapSec = 315, opm = 16.74, gainPct = 15.5, isTurbo = true, pts = { {33.27,41.06}, {41.95,44.1}, {42.9,46.05}, {44.35,48.74}, {49.69,41.09}, {56.57,36.79}, {54.31,55.23}, {57.62,57.22}, {59.78,60.24}, {58.05,78.11}, {56.05,77.73}, {52.15,71.42}, {49.44,69.65}, {46.63,74.34}, {45.46,81.29}, {38.49,82.18}, {34.87,75.65}, {23.84,71.54}, {17.83,74.42}, {12.62,75.88}, {17.02,59.01}, {23.13,56.79}, {23.75,62.67}, {28.23,66.84}, {36.95,66.93} } },
	[123] = { name = "Wintergrasp (Turbo)", mapID = 123, mode = "turbo", zw = 2975.0, zh = 1983.34, ores = 98, cavesCut = 0, covered = 75, pct = 76.5, yards = 5082, lapSec = 191, opm = 23.56, gainPct = 10.7, isTurbo = true, pts = { {35.55,16.25}, {49.76,33.39}, {59.79,21.14}, {71.06,21.19}, {77.47,64.22}, {65.83,56.17}, {52.29,54.69}, {49.06,48.15}, {40.66,55.85}, {32.29,52.68}, {22.59,63.71}, {24.66,47.54}, {28.04,43.77}, {29.6,23.29} } },
}

-- 3) Cross-Zone Twin Super-Loops (seamless border crossing in world yards!)
local TWIN_ROUTES = {
	["sb_wg"] = { key = "sb_wg", name = "Sholazar + Wintergrasp (Twin)", mode = "twin", isTwin = true, maps = { [119] = true, [123] = true }, ores = 293, covered = 293, pct = 100.0, yards = 20328, lapSec = 764, opm = 23.00, pts = { {33.47,35.58,119}, {34.78,37.75,119}, {39.08,35.85,119}, {46.84,42.1,119}, {35.1,47.99,119}, {37.87,51.33,119}, {35.16,54.24,119}, {31.6,55.91,119}, {29.94,61.89,119}, {40.12,72.58,119}, {53.14,75.47,119}, {42.54,64.27,119}, {53.3,62.99,119}, {55.8,63.88,119}, {61.75,67.91,119}, {63.04,63.33,119}, {58.47,55.52,119}, {56.45,45.43,119}, {46.2,23.6,119}, {56.63,24.45,119}, {60.98,34.6,119}, {66.92,36.24,119}, {68.24,39.18,119}, {65.58,45.37,119}, {66.54,54.63,119}, {69.38,57.63,119}, {71.3,60.56,119}, {76.61,53.26,119}, {28.48,18.51,123}, {37.26,16.96,123}, {50.27,44.93,123}, {60.75,20.16,123}, {69.79,24.56,123}, {67.44,39.78,123}, {73.13,45.02,123}, {80.61,44.9,123}, {76.33,57.04,123}, {80.45,64.25,123}, {83.97,68.52,123}, {83.47,73.64,123}, {75.67,83.8,123}, {61.53,83.68,123}, {64.86,76.97,123}, {66.05,56.14,123}, {38.52,54.8,123}, {73.02,72.02,119}, {14.07,35.46,123}, {17.8,43.12,123}, {26.92,57.14,123}, {23.82,61.1,123}, {20.17,64.32,123}, {8.19,62.71,123}, {61.69,77.45,119}, {57.87,80.27,119}, {58.12,84.6,119}, {57.57,86.13,119}, {35.91,86.48,119}, {33.53,79.25,119}, {26.07,83.9,119}, {23.89,82.4,119}, {23.03,79.99,119}, {20.78,57.63,119} } },
	["ic_sb"] = { key = "ic_sb", name = "Icecrown + Sholazar (Twin)", mode = "twin", isTwin = true, maps = { [118] = true, [119] = true }, ores = 501, covered = 501, pct = 100.0, yards = 33831, lapSec = 1272, opm = 23.63, pts = { {33.3,35.58,119}, {33.16,47.47,119}, {29.76,61.34,119}, {31.22,60.24,119}, {37.7,51.16,119}, {40.74,35.51,119}, {47.78,39.83,119}, {51.64,36.25,119}, {46.2,23.61,119}, {56.66,24.45,119}, {61.54,34.59,119}, {55.2,43.32,119}, {65.42,42.27,119}, {67.6,35.81,119}, {75.45,47.08,119}, {31.96,71.53,118}, {33.63,69.76,118}, {29.91,61.05,118}, {31.58,59.14,118}, {32.3,48.94,118}, {31.61,41.47,118}, {32.87,34.3,118}, {34.94,28.61,118}, {38.28,33.19,118}, {39.36,28.38,118}, {43.88,28.66,118}, {47.79,31.65,118}, {48.0,36.04,118}, {50.29,37.9,118}, {57.36,44.26,118}, {58.08,41.75,118}, {57.55,34.85,118}, {59.2,33.24,118}, {58.06,27.05,118}, {54.92,26.61,118}, {54.85,23.43,118}, {70.88,18.13,118}, {66.01,33.52,118}, {62.61,32.25,118}, {63.49,37.88,118}, {65.71,39.88,118}, {69.25,39.86,118}, {71.5,43.45,118}, {72.67,40.56,118}, {74.28,39.5,118}, {76.62,42.5,118}, {78.84,59.04,118}, {76.01,76.28,118}, {71.13,69.38,118}, {72.71,64.59,118}, {75.04,60.46,118}, {72.33,51.01,118}, {67.51,47.74,118}, {63.58,49.01,118}, {64.04,57.4,118}, {63.77,64.1,118}, {65.97,64.96,118}, {67.89,70.46,118}, {62.63,72.04,118}, {57.04,73.07,118}, {54.94,75.73,118}, {53.72,69.73,118}, {52.7,61.69,118}, {48.89,61.72,118}, {47.62,54.77,118}, {49.52,52.1,118}, {51.04,44.85,118}, {45.22,38.7,118}, {41.47,35.14,118}, {37.43,41.66,118}, {41.48,43.75,118}, {46.37,48.44,118}, {41.2,50.66,118}, {38.42,49.89,118}, {37.11,53.41,118}, {39.68,59.39,118}, {42.86,65.56,118}, {45.67,70.38,118}, {41.92,73.52,118}, {35.66,89.13,118}, {78.69,55.77,119}, {77.25,59.62,119}, {74.09,56.75,119}, {71.33,60.56,119}, {69.21,57.38,119}, {66.05,53.49,119}, {65.28,51.5,119}, {58.61,51.88,119}, {58.54,55.72,119}, {72.3,71.06,119}, {66.53,77.76,119}, {58.0,85.78,119}, {54.91,85.34,119}, {54.45,76.67,119}, {61.49,74.94,119}, {61.3,68.94,119}, {55.67,63.76,119}, {51.25,63.59,119}, {45.08,64.13,119}, {37.08,68.53,119}, {42.85,75.78,119}, {47.42,73.94,119}, {49.19,78.16,119}, {49.78,85.62,119}, {35.87,86.43,119}, {33.53,79.25,119}, {26.07,83.9,119}, {23.89,82.4,119}, {23.02,80.01,119}, {20.87,57.61,119} } },
}

local TWIN_BY_MAP = {
	[119] = "sb_wg",
	[123] = "sb_wg",
	[118] = "ic_sb",
}

PathfinderOreRoutes.ROUTES       = NORTHREND_ROUTES
PathfinderOreRoutes.TURBO_ROUTES = TURBO_ROUTES
PathfinderOreRoutes.TWIN_ROUTES  = TWIN_ROUTES
PathfinderOreRoutes.TWIN_BY_MAP  = TWIN_BY_MAP

-- Runtime state
local worldFrame     = nil
local worldLines     = {}
local worldStartMark = nil
local miniFrame      = nil
local miniLines      = {}
local lastWorldMapID = nil
local lastWorldMode  = nil
local lastWorldW     = 0
local lastWorldH     = 0

-- Autopilot Infinite Loop Arrow state
local arrowActive    = false
local arrowMapID     = nil
local arrowRoute     = nil
local arrowIdx       = 1
local arrowUid       = nil
local arrowAccum     = 0
local miniAccum      = 0
local wgBypassNoted  = false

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

local function ZoneToWorld(mapID, px100, py100)
	local r = ZONE_RECT[mapID]
	if not r then return nil, nil end
	return -(r.left - (px100 / 100) * r.zw), -(r.top - (py100 / 100) * r.zh)
end

local function WorldToZone(mapID, we, ws)
	local r = ZONE_RECT[mapID]
	if not r then return nil, nil end
	return ((r.left + we) / r.zw) * 100, ((r.top + ws) / r.zh) * 100
end

local function PointToWorld(route, pt)
	local m = pt[3] or route.mapID
	return ZoneToWorld(m, pt[1], pt[2])
end

local function IsWintergraspBattleActive()
	if not GetWintergraspWaitTime then return false end
	local wt = GetWintergraspWaitTime()
	return (wt == nil) or (wt <= 0)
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
			enabled = true,
			minimap = true,
			reverse = false,
			mode    = "full", -- "full" | "turbo" | "twin"
			turbo   = false,
		}
		Questie.db.profile.pfOreRoutes = cfg
	end
	if cfg.enabled == nil then cfg.enabled = true end
	if cfg.minimap == nil then cfg.minimap = true end
	if cfg.reverse == nil then cfg.reverse = false end
	if cfg.mode ~= "full" and cfg.mode ~= "turbo" and cfg.mode ~= "twin" then
		cfg.mode = cfg.turbo and "turbo" or "full"
	end
	cfg.turbo = (cfg.mode == "turbo")
	return cfg
end

PathfinderOreRoutes.GetConfig = GetConfig

function PathfinderOreRoutes:GetMode()
	local cfg = GetConfig()
	return (cfg and cfg.mode) or "full"
end

function PathfinderOreRoutes:HasTurboRoute(uiMapID)
	return uiMapID ~= nil and TURBO_ROUTES[uiMapID] ~= nil
end

function PathfinderOreRoutes:HasTwinRoute(uiMapID)
	return uiMapID ~= nil and TWIN_BY_MAP[uiMapID] ~= nil
end

function PathfinderOreRoutes:GetTwinRouteForMap(uiMapID)
	local k = uiMapID and TWIN_BY_MAP[uiMapID]
	return k and TWIN_ROUTES[k] or nil
end

function PathfinderOreRoutes:GetRouteForMap(uiMapID)
	if not uiMapID then return nil end
	-- If a Twin cross-zone arrow is actively running and covers this zone, keep displaying it seamlessly!
	if arrowActive and arrowRoute and arrowRoute.isTwin and arrowRoute.maps and arrowRoute.maps[uiMapID] then
		return arrowRoute
	end
	local cfg = GetConfig()
	local mode = (cfg and cfg.mode) or "full"
	if mode == "twin" then
		local tw = self:GetTwinRouteForMap(uiMapID)
		if tw then return tw end
	elseif mode == "turbo" then
		if TURBO_ROUTES[uiMapID] then return TURBO_ROUTES[uiMapID] end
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
	local baseName = r.name:gsub(" %(Turbo%)", ""):gsub(" %(Twin%)", "")
	local tag
	if r.isTwin then
		tag = "TWIN"
	elseif r.isTurbo then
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
		print("|cff38bdf8[Pathfinder Route]|r No farming session yet — press |cff4ade80Start Farming Arrow|r or mine an ore in Northrend to track live Ores/Hr.")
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

	local bw = 0.5 * (abs(L * c) + abs(W * s))
	local bh = 0.5 * (abs(L * s) + abs(W * c))
	if bw < 0.5 then bw = 0.5 end
	if bh < 0.5 then bh = 0.5 end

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

local function GetSegmentColor(route, isActiveLeg, isMini)
	if route.isTwin then
		if isActiveLeg then
			return 1.00, 0.86, 0.22, isMini and 0.94 or 0.98
		end
		return 0.20, 0.92, 0.54, isMini and 0.70 or 0.82
	elseif route.isTurbo then
		if isActiveLeg then
			return 0.22, 0.94, 1.00, isMini and 0.94 or 0.98
		end
		return 1.00, 0.74, 0.18, isMini and 0.68 or 0.82
	else
		if isActiveLeg then
			return 1.00, 0.82, 0.18, isMini and 0.90 or 0.96
		end
		return 0.20, 0.88, 1.00, isMini and 0.65 or 0.78
	end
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
		local badge = r.isTwin and "|cff4ade80TWIN CROSS-ZONE|r" or (r.isTurbo and "|cfffacc15TURBO OPEN-AIR|r" or "|cff38bdf8TRUE 100% OPEN-AIR|r")
		tip:AddLine("|cfffacc15Pathfinder Ore Loop|r — " .. r.name .. "  " .. badge, 1, 1, 1)
		local m = floor(r.lapSec / 60)
		local s = r.lapSec - m * 60
		tip:AddLine(format("Coverage: |cff4ade80%d / %d open-air ores (%.1f%%)|r inside cliff-safe 94yd radar", r.covered, r.ores, r.pct), 0.85, 0.90, 0.96)
		if r.cavesCut and r.cavesCut > 0 then
			tip:AddLine(format("Filtered: |cfff87171%d indoor cave/phased traps removed|r", r.cavesCut), 0.85, 0.78, 0.78)
		end
		tip:AddLine(format("Loop Length: |cff38bdf8%d yds|r  (~%dm %02ds @ 280%% flying · %.1f nodes/min)", r.yards, m, s, r.opm), 0.85, 0.90, 0.96)
		if r.isTwin then
			tip:AddLine("Cross-Zone: Seamless World Map, Minimap & TomTom arrow across border!", 0.45, 0.95, 0.65)
		end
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
		tip:AddLine("Shift+Click: Cycle Full / Turbo / Twin Mode", 1.0, 0.82, 0.25)
		tip:Show()
	end)
	mark:SetScript("OnLeave", function(self)
		if WorldMapTooltip and WorldMapTooltip:GetOwner() == self then WorldMapTooltip:Hide() end
		if GameTooltip and GameTooltip:GetOwner() == self then GameTooltip:Hide() end
	end)
	mark:SetScript("OnClick", function(_, btn)
		if IsShiftKeyDown and IsShiftKeyDown() then
			PathfinderOreRoutes:CycleMode()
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
	lastWorldMode = nil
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
	local modeKey = (route.isTwin and ("twin_" .. (route.key or ""))) or route.mode or "full"
	if not force and lastWorldMapID == uiMapID and lastWorldMode == modeKey and abs(mapW - lastWorldW) < 1 and abs(mapH - lastWorldH) < 1 then
		return
	end

	local f = EnsureWorldFrame()
	if not f then return end
	f:SetParent(WorldMapButton)
	f:SetAllPoints(WorldMapButton)
	f:SetFrameLevel((WorldMapButton:GetFrameLevel() or 5) + 3)

	lastWorldMapID = uiMapID
	lastWorldMode = modeKey
	lastWorldW, lastWorldH = mapW, mapH

	local pts = route.pts
	local n = #pts
	local lineW = max(36, floor(mapW * 0.046))
	local halfW, halfH = mapW * 0.5, mapH * 0.5
	local used = 0
	local isArrowOnThis = arrowActive and arrowRoute == route

	local function PtToCanvas(pt)
		if route.isTwin and pt[3] and pt[3] ~= uiMapID then
			local we, ws = ZoneToWorld(pt[3], pt[1], pt[2])
			if not we then return nil, nil end
			local lx, ly = WorldToZone(uiMapID, we, ws)
			if not lx then return nil, nil end
			return (lx / 100) * mapW, (1 - ly / 100) * mapH
		end
		return (pt[1] / 100) * mapW, (1 - pt[2] / 100) * mapH
	end

	for i = 1, n do
		local x1, y1 = PtToCanvas(pts[i])
		local x2, y2 = PtToCanvas(pts[(i % n) + 1])
		if x1 and x2 then
			local cx1, cy1, cx2, cy2 = x1, y1, x2, y2
			local ok = true
			if route.isTwin then
				local rx1, ry1, rx2, ry2 = ClipSegmentToBox(x1 - halfW, y1 - halfH, x2 - halfW, y2 - halfH, halfW - 1, halfH - 1)
				if rx1 then
					cx1, cy1, cx2, cy2 = rx1 + halfW, ry1 + halfH, rx2 + halfW, ry2 + halfH
				else
					ok = false
				end
			end
			if ok then
				used = used + 1
				local tex = worldLines[used]
				if not tex then
					tex = f:CreateTexture(nil, "ARTWORK")
					tex:SetTexture(LINE_TEX)
					worldLines[used] = tex
				end
				local isActiveLeg = false
				if isArrowOnThis then
					local prevIdx = cfg.reverse and ((arrowIdx % n) + 1) or (((arrowIdx - 2) % n) + 1)
					isActiveLeg = (cfg.reverse and i == arrowIdx) or (not cfg.reverse and i == prevIdx)
				end
				local r, g, b, a = GetSegmentColor(route, isActiveLeg, false)
				tex:SetVertexColor(r, g, b, a)
				DrawSegment(tex, f, cx1, cy1, cx2, cy2, isActiveLeg and (lineW * 1.25) or lineW)
			end
		end
	end
	for i = used + 1, #worldLines do
		worldLines[i]:Hide()
	end

	-- Position Start/End Loop Ring marker inside current map bounds
	if worldStartMark and pts[1] then
		local mp = nil
		if isArrowOnThis and pts[arrowIdx] then
			local cand = pts[arrowIdx]
			if not route.isTwin or cand[3] == uiMapID then mp = cand end
		end
		if not mp then
			if route.isTwin then
				for i = 1, n do
					if pts[i][3] == uiMapID then mp = pts[i]; break end
				end
			else
				mp = pts[1]
			end
		end
		if mp then
			worldStartMark._route = route
			worldStartMark._mapID = uiMapID
			if route.isTwin then
				worldStartMark.tex:SetVertexColor(1.00, 0.86, 0.22, 1.0)
			elseif route.isTurbo then
				worldStartMark.tex:SetVertexColor(0.22, 0.94, 1.00, 1.0)
			else
				worldStartMark.tex:SetVertexColor(0.98, 0.80, 0.22, 1.0)
			end
			worldStartMark:ClearAllPoints()
			worldStartMark:SetPoint("CENTER", f, "TOPLEFT", (mp[1] / 100) * mapW, -(mp[2] / 100) * mapH)
			worldStartMark:SetFrameLevel(f:GetFrameLevel() + 4)
			worldStartMark:Show()
		else
			worldStartMark:Hide()
		end
	end
end

-- Live Scrolling Minimap Route Renderer (Seamless Cross-Zone!) ------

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

	local px100 = (px <= 1) and (px * 100) or px
	local py100 = (py <= 1) and (py * 100) or py
	local pWe, pWs
	if route.isTwin then
		pWe, pWs = ZoneToWorld(uiMapID, px100, py100)
		if not pWe then HideMiniRoute(); return end
	else
		pWe = (px100 / 100) * route.zw
		pWs = (py100 / 100) * route.zh
	end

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
	local isArrowOnThis = arrowActive and arrowRoute == route
	local maxR = radiusYds * 1.6

	for i = 1, n do
		local a = pts[i]
		local b = pts[(i % n) + 1]
		local ax, ay, bx, by
		if route.isTwin then
			local awe, aws = PointToWorld(route, a)
			local bwe, bws = PointToWorld(route, b)
			if awe and bwe then
				ax, ay = awe - pWe, pWs - aws
				bx, by = bwe - pWe, pWs - bws
			end
		else
			ax = (a[1] / 100) * route.zw - pWe
			ay = pWs - (a[2] / 100) * route.zh
			bx = (b[1] / 100) * route.zw - pWe
			by = pWs - (b[2] / 100) * route.zh
		end

		if ax and not ((ax > maxR and bx > maxR) or (ax < -maxR and bx < -maxR) or (ay > maxR and by > maxR) or (ay < -maxR and by < -maxR)) then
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
				local isActiveLeg = false
				if isArrowOnThis then
					local prevIdx = cfg.reverse and ((arrowIdx % n) + 1) or (((arrowIdx - 2) % n) + 1)
					isActiveLeg = (cfg.reverse and i == arrowIdx) or (not cfg.reverse and i == prevIdx)
				end
				local r, g, b, al = GetSegmentColor(route, isActiveLeg, true)
				tex:SetVertexColor(r, g, b, al)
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

local function FindNearestIndex(route, playerMap, px, py)
	if not route or not px or not py then return 1 end
	local px100 = (px <= 1) and (px * 100) or px
	local py100 = (py <= 1) and (py * 100) or py
	local pWe, pWs
	if route.isTwin then
		pWe, pWs = ZoneToWorld(playerMap, px100, py100)
		if not pWe then return 1 end
	else
		pWe, pWs = (px100 / 100) * route.zw, (py100 / 100) * route.zh
	end
	local wgLock = route.isTwin and route.maps and route.maps[123] and IsWintergraspBattleActive()
	local bestIdx, bestD2 = 1, 1e18
	for i = 1, #route.pts do
		local pt = route.pts[i]
		if not (wgLock and pt[3] == 123) then
			local we, ws
			if route.isTwin then
				we, ws = PointToWorld(route, pt)
			else
				we, ws = (pt[1] / 100) * route.zw, (pt[2] / 100) * route.zh
			end
			if we then
				local dx, dy = we - pWe, ws - pWs
				local d2 = dx * dx + dy * dy
				if d2 < bestD2 then bestD2 = d2; bestIdx = i end
			end
		end
	end
	return bestIdx
end

local function NextValidIndex(route, idx, reverse)
	local n = #route.pts
	local wgLock = route.isTwin and route.maps and route.maps[123] and IsWintergraspBattleActive()
	if not wgLock then
		wgBypassNoted = false
		return idx
	end
	if route.pts[idx] and route.pts[idx][3] == 123 then
		if not wgBypassNoted then
			wgBypassNoted = true
			print("|cff4ade80[Pathfinder Route]|r Wintergrasp battle is active — auto-bypassing WG (looping Sholazar cleanly until battle ends).")
		end
		for _ = 1, n do
			idx = reverse and ((idx <= 1) and n or (idx - 1)) or ((idx % n) + 1)
			if route.pts[idx] and route.pts[idx][3] ~= 123 then
				return idx
			end
		end
	end
	return idx
end

local function SetArrowToIndex(route, idx)
	if not route or not route.pts[idx] then return false end
	local cfg = GetConfig()
	idx = NextValidIndex(route, idx, cfg and cfg.reverse)
	ClearArrowWaypoint()
	arrowRoute = route
	arrowIdx = idx
	local pt = route.pts[idx]
	local ptMap = pt[3] or route.mapID or arrowMapID
	arrowMapID = ptMap
	local title = format("Ore Loop #%d/%d (%s)", idx, #route.pts, route.name)
	if QuestieCompat and QuestieCompat.TomTom_AddWaypoint and ptMap then
		arrowUid = QuestieCompat.TomTom_AddWaypoint(title, ptMap, pt[1], pt[2])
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
		print("|cff38bdf8[Pathfinder Route]|r Open a Northrend zone map (e.g. Sholazar, Icecrown, Zul'Drak) to start an Ore Loop.")
		return false
	end

	local cfg = GetConfig()
	if cfg then cfg.enabled = true end

	local bestIdx = 1
	local inRouteZone = (uiMapID == targetMap) or (route.isTwin and route.maps and uiMapID and route.maps[uiMapID])
	if inRouteZone and px and py then
		bestIdx = FindNearestIndex(route, uiMapID, px, py)
	end

	ResetTelemetry(false)
	wgBypassNoted = false
	arrowActive = true
	arrowMapID = targetMap
	arrowRoute = route
	SetArrowToIndex(route, bestIdx)
	local dirTxt = (cfg and cfg.reverse) and "CCW" or "CW"
	local modeTxt = route.isTwin and "|cff4ade80Twin|r" or (route.isTurbo and "|cfffacc15Turbo|r" or "|cff38bdf8Full 100%|r")
	print(format("|cff38bdf8[Pathfinder Route]|r Started |cff4ade80%s|r [%s · %s · %d pts · %.1f%% open-air · #%d].",
		route.name, modeTxt, dirTxt, #route.pts, route.pct, arrowIdx))
	if PathfinderOreVeins and PathfinderOreVeins.RefreshOreMenu then
		PathfinderOreVeins:RefreshOreMenu()
	end
	return true
end

function PathfinderOreRoutes:StopLoopArrow()
	arrowActive = false
	arrowMapID = nil
	arrowRoute = nil
	ClearArrowWaypoint()
	self:RefreshWorldMap(true)
	if PathfinderOreVeins and PathfinderOreVeins.RefreshOreMenu then
		PathfinderOreVeins:RefreshOreMenu()
	end
end

function PathfinderOreRoutes:SetMode(mode)
	local cfg = GetConfig()
	if not cfg then return end
	if mode ~= "full" and mode ~= "turbo" and mode ~= "twin" then return end
	cfg.mode = mode
	cfg.turbo = (mode == "turbo")

	local curMap, px, py
	if QuestieCompat and QuestieCompat.GetCurrentPlayerPosition then
		curMap, px, py = QuestieCompat.GetCurrentPlayerPosition()
	end
	local viewMap = (QuestieCompat and QuestieCompat.GetCurrentUiMapID and QuestieCompat.GetCurrentUiMapID()) or curMap

	if arrowActive then
		local baseMap = (curMap and ZONE_RECT[curMap]) and curMap or (arrowMapID or viewMap)
		arrowRoute = nil -- allow GetRouteForMap to pick the newly requested mode!
		local newRoute = self:GetRouteForMap(baseMap)
		if newRoute then
			local inZone = curMap and (curMap == baseMap or (newRoute.isTwin and newRoute.maps and newRoute.maps[curMap]))
			local newIdx = (inZone and px and py) and FindNearestIndex(newRoute, curMap, px, py) or min(arrowIdx, #newRoute.pts)
			ResetTelemetry(true)
			SetArrowToIndex(newRoute, newIdx)
		end
	end

	local r = self:GetRouteForMap(viewMap or 119)
	if mode == "twin" then
		if r and r.isTwin then
			print(format("|cff38bdf8[Pathfinder Route]|r Mode: |cff4ade80Twin Cross-Zone|r — %s (%d/%d ores · %s · %.1f/min)",
				r.name, r.covered, r.ores, FormatDur(r.lapSec), r.opm))
		else
			print("|cff38bdf8[Pathfinder Route]|r Mode: |cff4ade80Twin Cross-Zone|r (available in Sholazar Basin, Wintergrasp & Icecrown)")
		end
	elseif mode == "turbo" then
		if r and r.isTurbo then
			print(format("|cff38bdf8[Pathfinder Route]|r Mode: |cfffacc15Turbo Open-Air|r — %s (%d/%d ores · %s · %.1f/min)",
				r.name, r.covered, r.ores, FormatDur(r.lapSec), r.opm))
		else
			print("|cff38bdf8[Pathfinder Route]|r Mode: |cfffacc15Turbo Open-Air|r")
		end
	else
		if r then
			print(format("|cff38bdf8[Pathfinder Route]|r Mode: |cff38bdf8Full 100%% Open-Air|r — %s (%d/%d ores · %s · %.1f/min)",
				r.name, r.covered, r.ores, FormatDur(r.lapSec), r.opm))
		else
			print("|cff38bdf8[Pathfinder Route]|r Mode: |cff38bdf8Full 100%% Open-Air|r")
		end
	end
	self:RefreshAll(true)
end

function PathfinderOreRoutes:CycleMode()
	local cfg = GetConfig()
	if not cfg then return end
	local viewMap = (QuestieCompat and QuestieCompat.GetCurrentUiMapID and QuestieCompat.GetCurrentUiMapID()) or arrowMapID
	local hasTwin = self:HasTwinRoute(viewMap)
	if cfg.mode == "full" then
		self:SetMode("turbo")
	elseif cfg.mode == "turbo" then
		self:SetMode(hasTwin and "twin" or "full")
	else
		self:SetMode("full")
	end
end

-- Backwards-compatible wrapper
function PathfinderOreRoutes:ToggleMode(forceTurbo)
	local cfg = GetConfig()
	if not cfg then return end
	if forceTurbo == true then
		self:SetMode("turbo")
	elseif forceTurbo == false then
		self:SetMode("full")
	else
		self:CycleMode()
	end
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
	if not arrowActive or not arrowRoute then return false end
	local route = arrowRoute
	if not (QuestieCompat and QuestieCompat.GetCurrentPlayerPosition) then return false end
	local uiMapID, px, py = QuestieCompat.GetCurrentPlayerPosition()
	if not uiMapID or not px or not py then return false end

	if route.isTwin then
		if not (route.maps and route.maps[uiMapID]) then return false end
	else
		if uiMapID ~= arrowMapID then return false end
	end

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
	local pYx, pYy, ax, ay, bx, by, prx, pry

	if route.isTwin then
		pYx, pYy = ZoneToWorld(uiMapID, px100, py100)
		ax, ay   = PointToWorld(route, pts[arrowIdx])
		bx, by   = PointToWorld(route, pts[nextIdx])
		prx, pry = PointToWorld(route, pts[prevIdx])
		if not (pYx and ax and bx and prx) then return false end
	else
		pYx, pYy = (px100 / 100) * route.zw, (py100 / 100) * route.zh
		ax, ay   = (pts[arrowIdx][1] / 100) * route.zw, (pts[arrowIdx][2] / 100) * route.zh
		bx, by   = (pts[nextIdx][1]  / 100) * route.zw, (pts[nextIdx][2]  / 100) * route.zh
		prx, pry = (pts[prevIdx][1]  / 100) * route.zw, (pts[prevIdx][2]  / 100) * route.zh
	end

	local dx, dy = ax - pYx, ay - pYy
	local d2 = dx * dx + dy * dy

	local pLegX, pLegY = ax - prx, ay - pry
	local prevLegLen = sqrt(pLegX * pLegX + pLegY * pLegY)
	local hitR = min(75, max(45, 0.65 * prevLegLen))
	local shouldAdvance = (d2 <= hitR * hitR)

	-- Smart Forward-Projection Auto-Advance (Zero Corner Backtracking)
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
		SetArrowToIndex(route, nextIdx)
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
	elseif arg == "twin" or arg == "cross" then
		self:SetMode("twin")
	elseif arg == "turbo" or arg == "max" then
		self:SetMode("turbo")
	elseif arg == "full" or arg == "100" or arg == "100%" then
		self:SetMode("full")
	elseif arg == "mode" then
		self:CycleMode()
	elseif arg == "stats" or arg == "rate" or arg == "ores" then
		self:PrintStats()
	else
		print("|cff38bdf8[Pathfinder Route]|r Commands (Northrend Optimal Closed Ore Loops):")
		print("  |cffffff00/pf route|r — Toggle glowing farm loop on World Map & Minimap")
		print("  |cffffff00/pf route arrow|r — Start infinite auto-advancing TomTom loop arrow")
		print("  |cffffff00/pf route stop|r — Stop loop arrow")
		print("  |cffffff00/pf route full|r — Full 100% Open-Air zone loop (cyan, zero pool-lock)")
		print("  |cffffff00/pf route turbo|r — Single-Zone Turbo Open-Air loop (gold, zero caves)")
		print("  |cffffff00/pf route twin|r — Twin Cross-Zone Super-Loop (green, Sholazar+WG / IC+Sholazar)")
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
