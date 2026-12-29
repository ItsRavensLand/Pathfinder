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

-- Precomputed Globally Optimal 100.0% Cliff-Safe (95yd CETSP) Loops — All 10 Northrend Zones
local NORTHREND_ROUTES = {
	[114] = { name = "Borean Tundra", zw = 5764.58, zh = 3843.75, ores = 106, covered = 106, pct = 100.0, yards = 15738, lapSec = 592, opm = 10.75, pts = { {24.41,23.4}, {29.75,19.95}, {30.1,28.01}, {37.08,24.0}, {37.52,25.12}, {41.47,40.35}, {48.71,43.3}, {50.73,43.05}, {51.88,35.27}, {42.39,15.2}, {45.37,14.86}, {50.7,14.15}, {56.16,11.36}, {61.08,13.25}, {62.01,14.38}, {60.18,25.09}, {61.94,36.23}, {64.5,35.99}, {69.62,25.26}, {74.33,16.08}, {78.38,20.69}, {92.93,33.57}, {89.76,42.68}, {85.4,45.22}, {80.41,42.64}, {78.07,30.07}, {73.99,29.96}, {72.01,39.5}, {72.34,44.38}, {68.87,46.44}, {64.25,47.74}, {61.69,51.65}, {57.64,55.77}, {58.26,61.41}, {53.55,71.86}, {49.59,53.63}, {45.24,62.26}, {38.99,71.01}, {31.87,60.38}, {24.53,38.83}, {24.31,34.36}, {22.29,28.83} } },
	[115] = { name = "Dragonblight", zw = 5608.33, zh = 3739.58, ores = 97, covered = 97, pct = 100.0, yards = 18132, lapSec = 682, opm = 8.54, pts = { {9.54,44.78}, {15.18,45.65}, {17.93,46.69}, {25.16,40.11}, {29.74,46.64}, {33.17,57.68}, {42.15,60.67}, {48.18,50.58}, {47.03,47.23}, {42.4,38.07}, {33.7,20.76}, {45.34,11.44}, {47.53,13.3}, {51.54,15.97}, {54.91,12.21}, {58.85,15.61}, {57.92,31.57}, {55.47,34.9}, {63.57,45.62}, {65.42,44.79}, {66.55,51.21}, {65.89,62.12}, {68.76,65.16}, {72.04,45.58}, {70.75,22.34}, {75.09,21.53}, {77.06,25.23}, {85.71,19.78}, {87.18,43.29}, {90.37,47.5}, {89.28,73.89}, {85.17,75.98}, {80.41,70.69}, {72.8,80.43}, {71.93,81.2}, {66.49,75.98}, {63.96,73.56}, {55.11,66.43}, {39.07,74.36}, {31.1,73.31}, {24.56,64.69}, {18.41,59.52}, {17.62,57.92} } },
	[116] = { name = "Grizzly Hills", zw = 5250.0, zh = 3500.0, ores = 60, covered = 60, pct = 100.0, yards = 10710, lapSec = 403, opm = 8.94, pts = { {22.64,29.98}, {26.31,38.06}, {37.66,39.77}, {43.4,46.35}, {48.81,47.57}, {52.24,46.15}, {53.41,42.4}, {50.74,37.43}, {52.21,20.43}, {54.22,22.32}, {59.38,20.77}, {64.89,19.78}, {70.17,15.58}, {70.13,20.37}, {67.53,26.87}, {68.48,30.81}, {68.06,37.15}, {74.05,37.37}, {77.61,55.44}, {62.92,63.79}, {57.05,59.99}, {45.75,60.03}, {40.66,66.57}, {31.28,55.92}, {29.57,50.63}, {24.92,52.35}, {13.32,60.49}, {11.68,47.18}, {13.29,45.87}, {17.97,37.8} } },
	[117] = { name = "Howling Fjord", zw = 6045.83, zh = 4031.25, ores = 115, covered = 115, pct = 100.0, yards = 17193, lapSec = 646, opm = 10.68, pts = { {28.78,6.69}, {37.29,8.99}, {39.24,17.1}, {44.29,11.45}, {54.36,16.68}, {59.66,23.78}, {62.42,22.13}, {69.29,11.9}, {71.24,13.38}, {70.78,22.43}, {70.3,27.98}, {75.32,36.65}, {76.59,39.12}, {77.35,46.04}, {75.88,54.15}, {73.91,61.13}, {75.47,66.34}, {70.65,71.57}, {61.66,80.31}, {57.8,76.9}, {47.55,72.15}, {45.55,62.67}, {34.4,77.53}, {31.47,65.1}, {28.55,54.71}, {33.96,51.9}, {38.0,53.24}, {45.42,53.17}, {50.13,55.98}, {51.93,57.46}, {59.5,61.09}, {65.24,62.64}, {68.18,58.34}, {65.24,55.22}, {62.82,54.71}, {63.67,39.82}, {58.89,37.41}, {50.97,33.09}, {47.93,35.38}, {43.43,32.15}, {38.97,28.85}, {27.07,28.86}, {26.34,23.03}, {22.16,24.79}, {20.4,22.93}, {23.69,15.29}, {27.23,13.65}, {29.18,10.52} } },
	[118] = { name = "Icecrown", zw = 6270.83, zh = 4181.25, ores = 385, covered = 385, pct = 100.0, yards = 20934, lapSec = 787, opm = 29.35, pts = { {35.8,28.13}, {39.09,27.01}, {47.6,30.47}, {47.5,34.59}, {49.81,33.7}, {54.26,24.03}, {57.68,25.98}, {62.74,23.04}, {70.88,18.18}, {67.32,31.4}, {68.2,34.76}, {71.55,43.35}, {72.67,40.59}, {74.27,39.55}, {76.55,42.3}, {76.95,54.35}, {75.17,54.2}, {74.47,57.7}, {72.61,62.85}, {76.74,64.34}, {77.55,62.47}, {79.4,61.16}, {83.24,69.87}, {77.2,70.4}, {75.84,76.32}, {70.12,69.23}, {67.86,70.67}, {66.11,65.09}, {63.62,63.8}, {64.02,57.24}, {63.49,49.56}, {66.97,45.62}, {63.39,37.0}, {62.35,32.5}, {60.14,32.73}, {57.57,34.87}, {58.44,40.14}, {57.41,44.2}, {52.13,44.36}, {49.55,52.04}, {48.03,50.91}, {46.53,48.63}, {40.98,46.68}, {41.3,42.87}, {43.41,38.55}, {41.7,35.22}, {38.9,35.14}, {37.57,41.98}, {38.1,48.86}, {37.22,53.71}, {38.34,55.88}, {42.36,54.27}, {52.57,60.53}, {48.77,62.94}, {48.08,69.97}, {52.67,71.66}, {58.58,74.01}, {56.09,78.63}, {55.67,88.12}, {50.9,85.7}, {48.71,82.74}, {37.37,89.31}, {42.55,65.06}, {37.82,64.29}, {33.8,67.21}, {33.72,69.62}, {30.92,68.99}, {30.2,60.58}, {32.05,57.77}, {32.33,49.56}, {31.63,41.46}, {32.01,36.85}, {34.65,29.32} } },
	[119] = { name = "Sholazar Basin", zw = 4356.25, zh = 2904.17, ores = 195, covered = 195, pct = 100.0, yards = 12368, lapSec = 465, opm = 25.16, pts = { {33.21,35.59}, {34.71,37.66}, {39.44,35.97}, {40.97,38.13}, {37.63,51.77}, {34.81,48.42}, {33.4,55.1}, {31.41,56.17}, {29.96,61.85}, {33.98,69.35}, {35.54,75.88}, {41.39,76.27}, {40.74,70.2}, {40.58,67.41}, {44.48,62.81}, {48.5,67.73}, {52.08,63.96}, {53.76,62.38}, {58.19,65.2}, {62.47,67.52}, {63.01,63.31}, {58.55,55.66}, {56.56,45.68}, {49.66,41.46}, {51.16,37.48}, {46.14,24.13}, {55.72,24.24}, {61.16,34.75}, {66.61,36.09}, {68.46,37.53}, {65.69,44.91}, {66.6,55.08}, {73.93,54.76}, {75.94,53.52}, {76.75,54.07}, {76.71,60.48}, {72.66,62.85}, {71.76,69.82}, {64.15,76.06}, {61.84,82.34}, {58.23,85.62}, {55.1,85.59}, {57.54,77.23}, {50.19,78.75}, {49.21,87.69}, {24.61,84.27}, {22.98,80.39}, {22.59,71.42}, {22.83,50.54} } },
	[120] = { name = "The Storm Peaks", zw = 7112.5, zh = 4741.65, ores = 156, covered = 156, pct = 100.0, yards = 15366, lapSec = 578, opm = 16.20, pts = { {29.55,42.05}, {34.9,43.22}, {34.31,49.53}, {37.09,52.6}, {42.3,43.8}, {43.81,33.34}, {48.57,35.13}, {57.61,42.14}, {60.08,42.27}, {60.69,44.9}, {67.08,42.87}, {71.79,53.57}, {73.17,57.5}, {75.64,60.74}, {79.25,71.08}, {67.24,60.89}, {66.88,59.51}, {64.29,59.79}, {64.36,63.71}, {62.26,64.05}, {59.68,63.49}, {58.16,59.76}, {48.8,70.32}, {44.16,75.94}, {47.44,86.17}, {36.85,88.49}, {31.99,83.77}, {34.48,82.29}, {43.94,70.41}, {44.95,59.58}, {44.9,56.54}, {41.29,64.59}, {40.38,62.82}, {34.73,69.26}, {32.97,66.92}, {29.21,65.84}, {26.34,67.44}, {24.1,63.96}, {26.99,60.25}, {26.25,50.63}, {28.76,50.11} } },
	[121] = { name = "Zul'Drak", zw = 4993.75, zh = 3329.17, ores = 104, covered = 104, pct = 100.0, yards = 11565, lapSec = 435, opm = 14.35, pts = { {33.7,40.01}, {41.12,42.81}, {44.26,48.82}, {48.63,42.58}, {58.2,36.98}, {70.8,30.67}, {71.31,28.92}, {77.82,25.49}, {78.97,26.86}, {73.25,49.55}, {61.6,55.96}, {56.21,47.54}, {50.85,67.57}, {58.58,76.38}, {59.6,81.58}, {52.33,76.13}, {45.4,75.56}, {44.28,81.32}, {39.46,82.85}, {28.79,73.71}, {23.35,69.53}, {19.28,73.69}, {12.54,75.7}, {13.97,55.32}, {22.82,56.43}, {22.85,63.35}, {35.39,70.12}, {36.84,67.55} } },
	[123] = { name = "Wintergrasp", zw = 2975.0, zh = 1983.34, ores = 98, covered = 98, pct = 100.0, yards = 7344, lapSec = 276, opm = 21.30, pts = { {29.74,20.9}, {36.08,17.32}, {49.71,33.37}, {60.59,20.47}, {69.76,24.6}, {67.4,39.5}, {73.31,44.99}, {80.56,44.88}, {76.61,56.9}, {80.24,63.81}, {84.79,71.28}, {82.5,74.96}, {75.87,83.58}, {61.27,82.98}, {65.3,71.02}, {66.02,56.28}, {52.48,54.85}, {49.22,48.22}, {40.71,55.68}, {33.94,53.34}, {20.13,64.27}, {8.32,62.86}, {10.9,54.27}, {17.09,42.52}, {23.72,43.85}, {29.52,44.46} } },
	[127] = { name = "Crystalsong Forest", zw = 2722.92, zh = 1814.58, ores = 8, covered = 8, pct = 100.0, yards = 3712, lapSec = 140, opm = 3.44, pts = { {27.19,20.9}, {60.34,41.25}, {90.27,59.63} } },
}

-- High-Yield Turbo Speed Loops (Max Ores/Min — skips low-density dead-end wings)
local TURBO_ROUTES = {
	[114] = { name = "Borean Tundra (Turbo)", zw = 5764.58, zh = 3843.75, ores = 106, covered = 76, pct = 71.7, yards = 10407, lapSec = 391, opm = 11.66, gainPct = 8.4, isTurbo = true, pts = { {48.99,15.99}, {56.61,10.88}, {62.04,13.9}, {60.33,24.1}, {61.6,35.84}, {64.46,36.04}, {65.2,32.69}, {74.42,16.13}, {78.22,20.51}, {93.02,33.99}, {89.6,42.4}, {86.37,45.17}, {80.28,42.44}, {78.19,30.2}, {74.29,29.73}, {72.33,37.83}, {72.32,44.83}, {68.99,46.32}, {65.37,47.42}, {61.68,51.65}, {57.64,55.67}, {58.67,60.07}, {53.72,71.89}, {50.11,62.48}, {47.35,60.52}, {49.85,54.69}, {50.33,46.33}, {50.62,43.2}, {51.48,39.71}, {51.88,35.19}, {50.95,30.71} } },
	[115] = { name = "Dragonblight (Turbo)", zw = 5608.33, zh = 3739.58, ores = 97, covered = 88, pct = 90.7, yards = 14960, lapSec = 562, opm = 9.39, gainPct = 9.9, isTurbo = true, pts = { {9.68,44.12}, {21.39,44.41}, {32.99,57.52}, {41.47,60.94}, {48.14,51.11}, {46.58,47.2}, {55.81,38.59}, {56.71,35.28}, {55.17,31.83}, {51.75,17.09}, {47.01,12.89}, {47.74,9.89}, {57.81,14.31}, {70.15,19.87}, {80.24,21.81}, {71.17,32.98}, {72.08,44.92}, {70.89,52.85}, {66.32,44.93}, {65.38,47.97}, {65.99,62.38}, {67.27,63.56}, {80.95,71.72}, {83.53,77.04}, {77.75,78.01}, {72.69,80.51}, {70.12,79.93}, {63.3,72.87}, {54.7,66.11}, {38.99,74.37}, {30.45,73.08}, {24.29,64.44}, {18.85,60.07}, {17.8,56.13}, {17.34,50.01} } },
	[116] = { name = "Grizzly Hills (Turbo)", zw = 5250.0, zh = 3500.0, ores = 60, covered = 36, pct = 60.0, yards = 6127, lapSec = 230, opm = 9.38, gainPct = 4.9, isTurbo = true, pts = { {52.59,19.83}, {64.58,20.0}, {70.16,15.57}, {70.13,20.39}, {67.39,27.68}, {68.48,30.73}, {68.11,37.25}, {74.04,37.3}, {77.63,55.46}, {62.93,63.85}, {57.3,60.1}, {46.1,62.06}, {48.69,50.05}, {52.9,43.95}, {52.61,40.74}, {50.71,37.34}, {52.2,24.71} } },
	[117] = { name = "Howling Fjord (Turbo)", zw = 6045.83, zh = 4031.25, ores = 115, covered = 100, pct = 87.0, yards = 13800, lapSec = 519, opm = 11.57, gainPct = 8.3, isTurbo = true, pts = { {28.78,6.69}, {37.29,8.99}, {39.24,17.1}, {44.29,11.45}, {54.36,16.68}, {59.7,23.76}, {70.44,26.71}, {70.37,27.96}, {75.32,36.65}, {76.59,39.12}, {77.35,46.04}, {75.88,54.15}, {73.91,61.13}, {75.47,66.34}, {70.65,71.57}, {61.66,80.31}, {57.8,76.9}, {47.55,72.15}, {45.56,62.67}, {46.63,53.23}, {51.93,57.46}, {59.5,61.09}, {65.24,62.64}, {68.18,58.34}, {65.24,55.22}, {62.82,54.71}, {63.67,39.82}, {58.89,37.41}, {50.97,33.09}, {47.93,35.38}, {43.43,32.15}, {38.97,28.85}, {27.07,28.86}, {26.34,23.03}, {22.16,24.79}, {20.4,22.93}, {23.69,15.29}, {27.23,13.65}, {29.18,10.52} } },
	[118] = { name = "Icecrown (Turbo)", zw = 6270.83, zh = 4181.25, ores = 385, covered = 302, pct = 78.4, yards = 12951, lapSec = 487, opm = 37.22, gainPct = 26.8, isTurbo = true, pts = { {38.61,36.02}, {40.7,35.06}, {43.89,37.53}, {47.39,34.83}, {50.51,30.32}, {55.64,25.1}, {56.95,26.05}, {57.78,32.12}, {58.43,33.84}, {60.59,32.49}, {65.28,30.71}, {63.13,35.88}, {64.11,38.94}, {66.99,45.09}, {69.63,39.9}, {70.8,40.51}, {72.25,43.36}, {76.42,49.77}, {75.58,63.24}, {79.01,64.53}, {80.78,68.29}, {67.65,68.81}, {65.5,63.98}, {64.73,62.96}, {64.05,57.62}, {62.16,48.96}, {58.83,45.23}, {58.04,42.28}, {57.59,40.44}, {49.87,48.62}, {47.33,47.99}, {49.16,53.4}, {47.32,55.66}, {49.11,62.33}, {51.35,64.31}, {56.09,84.41}, {53.69,86.82}, {52.32,86.95}, {34.78,70.6}, {34.53,68.22}, {38.65,62.55}, {37.46,53.0}, {38.04,50.04}, {42.45,44.76}, {39.02,41.29}, {37.59,41.79} } },
	[119] = { name = "Sholazar Basin (Turbo)", zw = 4356.25, zh = 2904.17, ores = 195, covered = 165, pct = 84.6, yards = 10023, lapSec = 377, opm = 26.27, gainPct = 4.4, isTurbo = true, pts = { {33.47,35.71}, {39.12,35.04}, {35.26,43.25}, {35.72,46.86}, {37.83,50.86}, {37.45,51.5}, {35.34,54.29}, {31.76,55.73}, {34.38,62.72}, {37.96,69.94}, {40.74,73.07}, {46.4,69.35}, {47.57,62.97}, {56.66,64.98}, {58.13,58.36}, {56.55,45.65}, {51.15,42.39}, {58.45,34.68}, {60.19,32.63}, {64.5,35.48}, {66.65,55.32}, {72.44,54.58}, {76.56,53.29}, {76.77,60.36}, {63.18,65.49}, {61.98,69.89}, {61.18,77.49}, {59.75,78.24}, {58.1,85.69}, {54.83,85.19}, {53.24,78.17}, {51.97,79.22}, {49.09,87.38}, {37.85,84.84}, {34.59,81.95}, {23.93,82.6}, {23.05,79.99}, {20.77,57.64} } },
	[120] = { name = "The Storm Peaks (Turbo)", zw = 7112.5, zh = 4741.65, ores = 156, covered = 128, pct = 82.1, yards = 10561, lapSec = 397, opm = 19.34, gainPct = 19.4, isTurbo = true, pts = { {29.76,45.31}, {59.91,41.99}, {60.6,44.72}, {64.94,44.1}, {71.2,57.25}, {69.96,61.41}, {66.59,62.16}, {66.87,59.47}, {64.15,60.45}, {63.43,64.11}, {59.9,63.68}, {58.28,59.88}, {47.8,70.96}, {43.01,63.84}, {41.2,62.94}, {44.83,73.27}, {43.98,75.65}, {42.29,75.45}, {40.66,75.57}, {34.41,81.41}, {32.82,80.67}, {36.01,68.45}, {33.36,67.13}, {30.73,65.84}, {28.66,63.14}, {26.11,67.42}, {24.04,62.74}, {26.56,55.81}, {28.68,50.14} } },
	[121] = { name = "Zul'Drak (Turbo)", zw = 4993.75, zh = 3329.17, ores = 104, covered = 88, pct = 84.6, yards = 8490, lapSec = 319, opm = 16.54, gainPct = 15.3, isTurbo = true, pts = { {33.7,40.01}, {41.12,42.81}, {44.26,48.82}, {48.61,42.59}, {56.75,37.01}, {53.54,54.25}, {57.65,57.27}, {59.77,60.26}, {58.26,74.46}, {57.81,78.32}, {55.82,77.39}, {50.47,68.73}, {46.91,75.06}, {44.22,81.41}, {37.91,82.25}, {28.91,73.65}, {23.59,71.69}, {19.33,73.66}, {12.62,75.84}, {15.35,65.47}, {17.5,59.36}, {20.63,57.71}, {23.05,56.81}, {22.87,63.36}, {35.39,70.12}, {36.84,67.55} } },
	[123] = { name = "Wintergrasp (Turbo)", zw = 2975.0, zh = 1983.34, ores = 98, covered = 75, pct = 76.5, yards = 5041, lapSec = 189, opm = 23.75, gainPct = 11.5, isTurbo = true, pts = { {29.75,20.91}, {36.08,17.32}, {49.71,33.37}, {60.59,20.47}, {69.76,24.6}, {78.01,63.77}, {66.02,56.28}, {52.48,54.85}, {49.22,48.22}, {40.71,55.68}, {33.94,53.34}, {23.06,63.91}, {24.83,45.73}, {29.28,44.81} } },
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
