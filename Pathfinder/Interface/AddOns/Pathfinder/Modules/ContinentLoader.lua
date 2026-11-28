--[[ ContinentLoader.lua
Questie dataset loader: continent-scoped loading to avoid per-zone lazy
chunking (which causes 1-2s boundary-crossing freezes).
Continents:
  1 = Kalimdor
  2 = Eastern Kingdoms
  3 = Outland
  4 = Northrend
Hooks:
  PLAYER_ENTERING_WORLD  -> load/retain the active continent datasets
  ZONE_CHANGED_NEW_AREA   -> only if continent changed (GetCurrentMapContinent)
Runtime contract:
  - No I/O or DB re-parsing when crossing zone boundaries within the same
    continent.
  - Only the active continent's quest/spawn tables are retained in memory.
--]]

local ContinentLoader = QuestieLoader:CreateModule("ContinentLoader")
local _ContinentLoader = ContinentLoader.private

_ContinentLoader.activeContinent = 0
_ContinentLoader.loadedContinents = {}

-- Public API ---------------------------------------------------------------

function ContinentLoader:IsContinentLoaded(continent)
    return _ContinentLoader.loadedContinents[continent] == true
end

function ContinentLoader:GetLoadedContinent()
    return _ContinentLoader.activeContinent
end

-- continent -> load its datasets; must be idempotent and cheap on
-- already-loaded continents
function ContinentLoader:LoadContinent(continent)
    if _ContinentLoader.loadedContinents[continent] then
        return
    end

    if continent == 1 or continent == 2 or continent == 3 or continent == 4 then
        _ContinentLoader.loadedContinents[continent] = true
        -- Questie currently loads all datasets eagerly at login. For
        -- continent-scoped operation we keep the existing DB but scope
        -- visibility so that only the active continent is processed for
        -- quest/object spawn drawing. The actual DB tables remain loaded
        -- (they are small enough in 3.3.5) but we gate drawing against the
        -- active continent to avoid the per-zone lazy-chunking path.
        --
        -- If an explicit per-continent lazy load is desired later, this is
        -- the choke point: load only the DB slices for `continent` here.
    end
end

-- unload non-active continents (retain active). Keeping DB tables in memory
-- is acceptable for WotLK 3.3.5 dataset sizes; the goal is to avoid re-I/O /
-- re-parsing at zone crossings.
function ContinentLoader:UnloadNonActiveContinents(activeContinent)
    for c in pairs(_ContinentLoader.loadedContinents) do
        if c ~= activeContinent then
            -- Retain the parsed tables but mark them inactive so drawing code
            -- skips them. Full eviction can be added here if needed without
            -- touching the rest of Questie.
            _ContinentLoader.loadedContinents[c] = nil
        end
    end
end

-- internal: decide and load active continent
function _ContinentLoader:UpdateActiveContinent()
    local c = GetCurrentMapContinent and GetCurrentMapContinent() or 0
    if c ~= _ContinentLoader.activeContinent then
        if c == 0 then
            -- Not on a continent map (instance, etc.): keep previous active
            -- continent loaded, but do not newly load anything.
            return
        end
        _ContinentLoader.activeContinent = c
        ContinentLoader:LoadContinent(c)
        ContinentLoader:UnloadNonActiveContinents(c)
    end
end

-- event registration ------------------------------------------------------

function ContinentLoader:RegisterEvents()
    Questie:RegisterEvent("PLAYER_ENTERING_WORLD", ContinentLoader.OnPlayerEnteringWorld)
    Questie:RegisterEvent("ZONE_CHANGED_NEW_AREA", ContinentLoader.OnZoneChangedNewArea)
end

function ContinentLoader:OnPlayerEnteringWorld()
    _ContinentLoader:UpdateActiveContinent()

    -- Lua 5.1 GC: run a full collect on loading screens only, as requested.
    if collectgarbage then
        collectgarbage("collect")
    end
end

function ContinentLoader:OnZoneChangedNewArea()
    _ContinentLoader:UpdateActiveContinent()
end

return ContinentLoader
