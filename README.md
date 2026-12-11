# Pathfinder

<p align="center">
  <img src="assets/icon-small.png" alt="Pathfinder Icon" />
</p>

> **All-in-One World Map, Quest Intelligence & Tactical Navigation Suite for World of Warcraft: Wrath of the Lich King (3.3.5a / 12340)**

[![WoW Version](https://img.shields.io/badge/WoW-3.3.5a%20(12340)-blue.svg?style=flat-square&logo=worldofwarcraft)](https://github.com/ItsRavensLand/Pathfinder)
[![Lua Version](https://img.shields.io/badge/Lua-5.1%20JIT%20Compatible-000080.svg?style=flat-square&logo=lua)](https://github.com/ItsRavensLand/Pathfinder)
[![License](https://img.shields.io/badge/License-MIT-green.svg?style=flat-square)](LICENSE)
[![Status](https://img.shields.io/badge/Status-Active%20Development-success.svg?style=flat-square)](https://github.com/ItsRavensLand/Pathfinder)
[![Memory Footprint](https://img.shields.io/badge/Lua%20Heap-~25%20MB%20(Optimized)-brightgreen.svg?style=flat-square)](https://github.com/ItsRavensLand/Pathfinder)

---

<p align="center">
  <img src="assets/banner.svg" alt="Pathfinder Navigation Suite" width="100%">
</p>

---

## ■ Overview

In legacy **World of Warcraft: Wrath of the Lich King (3.3.5a)**, players typically manage three separate, uncoordinated navigation addons:
1. A map zoom/windowing addon (**Leatrix Maps** or **Magnify**)
2. A quest database addon (**Questie**)
3. A waypoint and 3D directional arrow addon (**TomTom**)

Running these as detached entities introduces severe architectural friction:
- **Hook Collisions:** Each addon fights over hooks on `WorldMapFrame` and `WorldMapDetailFrame`.
- **Coordinate Drift:** Zooming or dragging the map causes pins to slide across coordinates or shrink to microscopic 1-pixel dots.
- **Memory Bloat:** Redundant library copies (`Ace3`, `Astrolabe`, `HereBeDragons`) and untrimmed localization tables bloat the Lua heap past **100–120 MB**, triggering aggressive Lua 5.1 Garbage Collection stutters in combat and loading screens.
- **Frictional Workflow:** Clicking a quest pin on the map cannot automatically steer the 3D direction arrow without manually re-typing `/way` coordinates.

**Pathfinder** solves this fundamentally by synthesizing all three subsystems into a **single, unified, high-performance engine**.

---

## ■ Architectural Subsystems

```
                 ┌─────────────────────────────────────────┐
                 │             PATHFINDER CORE             │
                 │       [ High-Performance Kernel ]       │
                 └────────────────────┬────────────────────┘
                                      │
           ┌──────────────────────────┼──────────────────────────┐
           ▼                          ▼                          ▼
┌──────────────────────┐   ┌──────────────────────┐   ┌──────────────────────┐
│      MAP CANVAS      │   │      QUEST INTEL     │   │     TACTICAL HUD     │
│    (Leatrix Maps)    │   │    (Questie Engine)  │   │    (TomTom Engine)   │
├──────────────────────┤   ├──────────────────────┤   ├──────────────────────┤
│ • Smooth Wheel Zoom  │   │ • WotLK Database     │   │ • Crazy Arrow 3D HUD │
│ • Windowed Scaling   │   │ • Objective Trackers │   │ • Exact /way Engine  │
│ • Fluid Drag-to-Pan  │   │ • NPC/Item Spawns    │   │ • Distance Readout   │
│ • Fog of War Reveal  │   │ • Zero-GC Hotpaths   │   │ • Dynamic Waypoints  │
│ • High-Res Coords    │   │ • Purged 71MB Bloat  │   │ • Audio Ping Alerts  │
└──────────┬───────────┘   └──────────┬───────────┘   └──────────┬───────────┘
           │                          │                          │
           └──────────────────────────┼──────────────────────────┘
                                      │
                                      ▼
             ┌──────────────────────────────────────────────────┐
             │                DIRECT EVENT BRIDGE               │
             │   Left-Click Quest Pin  ==>  Locks Crazy Arrow   │
             └──────────────────────────────────────────────────┘
```

### 1. Map Canvas Engine
- **Seamless Zoom & Pan:** Smooth mousewheel zooming and drag-to-pan directly integrated with the world map frame.
- **Minimalist Windowed Mode:** Toggle between fullscreen immersion and clean, resizable windowed frames (`rounding = 0`).
- **Fog of War Removal:** Reveals unexplored regions without altering Blizzard's underlying map frame hierarchy.
- **Coordinate Precision:** High-frequency, low-overhead player and cursor coordinates fixed to the map footer.

### 2. Quest Intelligence Engine
- **Stripped & Streamlined:** Purged 71 MB of dead build scripts, duplicate libraries, Season of Discovery databases, and 36 foreign quest/NPC/item database lookup packs, reducing memory from ~120 MB to **~25 MB**.
- **Zero-GC Hotpaths:** Replaced ephemeral per-frame table/string allocations across waypoint pools, coordinate readouts, map hover labels, and trackers with throttled updates and persistent recycled tables.
- **Accurate Objective Pins:** Markers for quest givers, quest turn-ins, and active multi-objective requirements.

### 3. Tactical Guidance Engine
- **Crazy Arrow 3D HUD:** Ultra-responsive 3D directional arrow with color-coded distance interpolation (Green = Close, Yellow = Medium, Red = Far).
- **Exact Coordinate Waypoints:** Full support for `/way [Zone] X Y [Description]`.
- **Audio Feedback:** Subtle audio cue when reaching destination radii.

### 4. Direct Event Bridge
- **One-Click Waypointing:** Left-clicking any quest pin on the world map directly registers a waypoint in the navigation layer and locks the Crazy Arrow onto the target. No manual `/way` typing required.

---

## ■ Performance Benchmarks

| Metric | Legacy 3-Addon Setup | Pathfinder Unified Suite | Improvement |
| :--- | :--- | :--- | :--- |
| **Loaded Addons Count** | 3 Addons (6+ packages) | **1 Integrated Addon** | **-66% Overhead** |
| **Lua Heap Memory** | ~90 MB – 125 MB | **~24 MB – 32 MB** | **~75% Reduction** |
| **Loading Parse Time** | 1.536 s | **0.232 s** | **6.6x Faster** |
| **Garbage Collection Spikes** | Frequent (80-120 ms stutters) | **Near-Zero (Smoothed)** | **Rock Solid FPS** |
| **Pin Drift on Zoom** | Severe (Coordinates slide) | **Zero (Native Frame Anchor)** | **100% Stable** |

---

## ■ Slash Commands

```text
/pf                  Open the main Pathfinder settings dashboard
/pf map              Toggle map canvas options (zoom, scale, fog of war)
/pf arrow            Toggle or reposition the Crazy Arrow HUD
/pf quest            Configure quest marker filters and tracker visibility
/way [zone] x y name Set a custom navigation waypoint manually
/way reset all       Clear all active waypoints
/cway                Lock the Crazy Arrow onto the closest waypoint
```

---

## ■ Installation

Choose one of the two packages on the [Releases](https://github.com/ItsRavensLand/Pathfinder/releases/latest) page:

### Option 1 — All-in-One Bundle with Classic & TBC Dungeon Maps (Recommended)
1. Download [`Pathfinder-v1.2.0-With-DungeonMaps.zip`](https://github.com/ItsRavensLand/Pathfinder/releases/download/v1.2.0/Pathfinder-v1.2.0-With-DungeonMaps.zip) (includes Pathfinder + 56 Classic/TBC dungeon maps from [Trimitor/WDM-patch](https://github.com/Trimitor/WDM-patch)).
2. Extract it **directly into your main `World of Warcraft 3.3.5a/` folder** (the folder containing `Wow.exe`) and merge/overwrite `Interface/` and `Data/` when asked.
3. Launch WoW and make sure `Pathfinder` is enabled in the **AddOns** menu.

### Option 2 — Addon Only (No MPQ Patch)
1. Download [`Pathfinder-v1.2.0.zip`](https://github.com/ItsRavensLand/Pathfinder/releases/download/v1.2.0/Pathfinder-v1.2.0.zip).
2. Extract the `Pathfinder` folder into:
   ```text
   World of Warcraft/Interface/AddOns/Pathfinder/
   ```
3. Ensure the folder is named strictly `Pathfinder`, then launch WoW and enable it in **AddOns**.
   *(If cloning from Git instead of downloading a release archive, copy `Pathfinder/Interface/AddOns/Pathfinder` into `World of Warcraft/Interface/AddOns/Pathfinder`.)*

---

## ■ Development & Architecture

- **Client:** World of Warcraft 3.3.5a (Build 12340 / WotLK)
- **Engine:** Lua 5.1 / Blizzard FrameXML (WoW64 & Wine/DXVK optimized)
- **UI Architecture:** Dark, geometric, minimal flat styling (`rounding = 0`)
- **Compatibility:** Fully compatible with **ElvUI 6.09**, custom action bars, and unit frames.

---

## ■ Authors & Credits

- **Architect & Lead Developer:** [ItsRavensLand](https://github.com/ItsRavensLand)
- **Upstream Foundations:**
  - Leatrix Maps Engine by *Leatrix*
  - Questie Database Engine by *Aero/Biglad/QuestieDev*
  - TomTom Guidance Engine by *Cladhaire*

---

## ■ License

Distributed under the **MIT License**. See `LICENSE` for more information.
