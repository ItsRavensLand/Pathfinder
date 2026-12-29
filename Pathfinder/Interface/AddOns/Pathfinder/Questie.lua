local band = bit.band

-------------------------
--Import modules.
-------------------------
---@type QuestieOptionsDefaults
local QuestieOptionsDefaults = QuestieLoader:ImportModule("QuestieOptionsDefaults")
---@type QuestieEventHandler
local QuestieEventHandler = QuestieLoader:ImportModule("QuestieEventHandler")
---@type QuestieQuest
local QuestieQuest = QuestieLoader:ImportModule("QuestieQuest")
---@type TrackerBaseFrame
local TrackerBaseFrame = QuestieLoader:ImportModule("TrackerBaseFrame")
---@type QuestieValidateGameCache
local QuestieValidateGameCache = QuestieLoader:ImportModule("QuestieValidateGameCache")
---@type QuestieLib
local QuestieLib = QuestieLoader:ImportModule("QuestieLib");
---@type QuestieSlash
local QuestieSlash = QuestieLoader:ImportModule("QuestieSlash");

local function PathfinderOnSlash(input)
    input = string.trim(input or "", " ")
    local cmd = string.lower(input)

    if cmd == "" then
        if PathfinderHub and PathfinderHub.Toggle then
            PathfinderHub:Toggle()
        else
            QuestieSlash.HandleCommands("")
        end
        return
    elseif cmd == "quest" or cmd == "quests" then
        if PathfinderHub and PathfinderHub.Open then
            PathfinderHub:Open("quests")
        else
            QuestieSlash.HandleCommands("")
        end
        return
    elseif cmd == "map" then
        if PathfinderHub and PathfinderHub.Open then
            PathfinderHub:Open("map")
        elseif SlashCmdList and SlashCmdList["Leatrix_Maps"] then
            SlashCmdList["Leatrix_Maps"]("")
        else
            print("|cff00ff00[Pathfinder]|r Map settings are not ready yet.")
        end
        return
    elseif cmd == "arrow" then
        if PathfinderHub and PathfinderHub.Open then
            PathfinderHub:Open("arrow")
        elseif TomTom and TomTom.OpenConfig then
            TomTom:OpenConfig()
        elseif SlashCmdList and SlashCmdList["TOMTOM"] then
            SlashCmdList["TOMTOM"]("")
        else
            print("|cff00ff00[Pathfinder]|r Waypoint arrow settings are not ready yet.")
        end
        return
    elseif cmd == "ores" or cmd == "ore menu" then
        if PathfinderHub and PathfinderHub.Open then
            PathfinderHub:Open("ores")
        end
        return
    elseif cmd == "ore" or cmd == "mine" or cmd == "mining" or string.sub(cmd, 1, 4) == "ore " or string.sub(cmd, 1, 5) == "mine " then
        local arg = string.match(input, "^%S+%s*(.*)$") or ""
        if PathfinderOreVeins and PathfinderOreVeins.HandleSlash then
            PathfinderOreVeins:HandleSlash(arg)
        else
            print("|cff00ff00[Pathfinder]|r Ore Veins module is not ready yet.")
        end
        return
    elseif cmd == "route" or cmd == "routes" or cmd == "loop" or string.sub(cmd, 1, 6) == "route " or string.sub(cmd, 1, 5) == "loop " then
        local arg = string.match(input, "^%S+%s*(.*)$") or ""
        if PathfinderOreRoutes and PathfinderOreRoutes.HandleSlash then
            PathfinderOreRoutes:HandleSlash(arg)
        else
            print("|cff00ff00[Pathfinder]|r Ore Routes module is not ready yet.")
        end
        return
    elseif cmd == "help" or cmd == "?" then
        print("|cff00ff00[Pathfinder]|r Commands:")
        print("  |cffffff00/pf|r - Open unified Pathfinder Settings Hub (Quests / Arrow / Map / Ores)")
        print("  |cffffff00/pf quest|r | |cffffff00/pf arrow|r | |cffffff00/pf map|r | |cffffff00/pf ores|r - Jump to a specific tab")
        print("  |cffffff00/pf ore [all|wotlk|titanium|saronite|cobalt|alpha 70|fade|rings|icons]|r - Quick Ore Veins command")
        print("  |cffffff00/pf route [on|off|arrow|stop|flip|mini]|r - Optimal Northrend closed ore farming loops")
        print("  |cffffff00/way [zone] x y [desc]|r - Set a waypoint")
        print("  |cffffff00/pf <questie cmd>|r - Forward to Questie (e.g. toggle, tracker, journey)")
        return
    end

    QuestieSlash.HandleCommands(input)
end

function Questie:OnInitialize()
    -- This has to happen OnInitialize to be available asap
    Questie.db = LibStub("AceDB-3.0"):New("QuestieConfig", QuestieOptionsDefaults:Load(), true)

    -- These events basically all mean the same: The active profile changed.
    Questie.db.RegisterCallback(Questie, "OnProfileChanged", "RefreshConfig")
    Questie.db.RegisterCallback(Questie, "OnProfileCopied", "RefreshConfig")
    Questie.db.RegisterCallback(Questie, "OnProfileReset", "RefreshConfig")

    QuestieEventHandler:RegisterEarlyEvents()

    local addon = self or Questie
    if addon and addon.RegisterChatCommand then
        addon:RegisterChatCommand("pathfinder", PathfinderOnSlash)
        addon:RegisterChatCommand("pf", PathfinderOnSlash)
    end
end

local pfWatchFrameHooked = false
local pfPendingWatchState = nil
local pfWatchRegenFrame = nil

local function Pathfinder_ShouldHideWatchFrame()
    if not (Questie and Questie.db and Questie.db.profile) then
        return false
    end
    if Questie.db.profile.trackerEnabled then
        return not Questie.db.profile.showBlizzardQuestTimer
    end
    return Questie.db.profile.hideBlizzardTracker == true
end

local function Pathfinder_SetWatchFrameShown(shouldShow)
    if not WatchFrame then return end
    if InCombatLockdown() then
        pfPendingWatchState = shouldShow
        if not pfWatchRegenFrame then
            pfWatchRegenFrame = CreateFrame("Frame")
            pfWatchRegenFrame:SetScript("OnEvent", function(self)
                self:UnregisterEvent("PLAYER_REGEN_ENABLED")
                if pfPendingWatchState ~= nil and WatchFrame and not InCombatLockdown() then
                    local state = pfPendingWatchState
                    pfPendingWatchState = nil
                    if state then
                        WatchFrame:Show()
                    else
                        WatchFrame:Hide()
                    end
                end
            end)
        end
        pfWatchRegenFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    pfPendingWatchState = nil
    if shouldShow then
        WatchFrame:Show()
    else
        WatchFrame:Hide()
    end
end
Questie.SetWatchFrameShown = Pathfinder_SetWatchFrameShown

function Questie:OnEnable()
    if (Questie.IsWotlk or QuestieCompat.Is335) and WatchFrame then
        if not pfWatchFrameHooked then
            pfWatchFrameHooked = true
            WatchFrame:HookScript("OnShow", function()
                if Pathfinder_ShouldHideWatchFrame() then
                    Pathfinder_SetWatchFrameShown(false)
                end
            end)
        end
        if Pathfinder_ShouldHideWatchFrame() then
            Pathfinder_SetWatchFrameShown(false)
        end
    end
end

function Questie:OnDisable()
    if Questie.IsWotlk or QuestieCompat.Is335 then
        -- Called when the addon is disabled
        Pathfinder_SetWatchFrameShown(true)
    end
end

function Questie:RefreshConfig(_, db, profileName)
    Questie:SetIcons()
    QuestieQuest:SmoothReset()
    TrackerBaseFrame:OnProfileChange()
    Questie:Debug(Questie.DEBUG_DEVELOP, "Switched Ace Profile!")
end

--- Colorize a string with a color code
---@param str string @The string colorize
--Name or string in the format "RRGGBB" i.e "FF0000" for red
---@param color "red"|"gray"|"purple"|"blue"|"lightBlue"|"reputationBlue"|"yellow"|"orange"|"green"|"white"|"gold"|string
---@return string
function Questie:Colorize(str, color)
    local c = "|cFF" .. color;

    if color == "red" then
        c = "|cFFff0000";
    elseif color == "gray" then
        c = "|cFFa6a6a6";
    elseif color == "purple" then
        c = "|cFFB900FF";
    elseif color == "blue" then
        c = "|cB900FFFF";
    elseif color == "lightBlue" then
        c = "|cB900FFFF";
    elseif color == "reputationBlue" then
        c = "|cFF8080ff";
    elseif color == "yellow" then
        c = "|cFFffff00";
    elseif color == "orange" then
        c = "|cFFFF6F22";
    elseif color == "green" then
        c = "|cFF00ff00";
    elseif color == "white" then
        c = "|cFFffffff";
    elseif color == "gold" then
        c = "|cFFffd100" -- this is the default game font
    end

    return c .. str .. "|r"
end

function Questie:GetClassColor(class)
    class = string.lower(class);

    if class == 'deathknight' then
        return '|cFFC41F3B';
    elseif class == 'druid' then
        return '|cFFFF7D0A';
    elseif class == 'hunter' then
        return '|cFFABD473';
    elseif class == 'mage' then
        return '|cFF69CCF0';
    elseif class == 'paladin' then
        return '|cFFF58CBA';
    elseif class == 'priest' then
        return '|cFFFFFFFF';
    elseif class == 'rogue' then
        return '|cFFFFF569';
    elseif class == 'shaman' then
        return '|cFF0070DE';
    elseif class == 'warlock' then
        return '|cFF9482C9';
    elseif class == 'warrior' then
        return '|cFFC79C6E';
    else
        return '|cffff0000'; -- error red
    end
end

function Questie:Error(...)
    Questie:Print("|cffff0000[ERROR]|r", ...)
end

function Questie:Warning(...)
    if Questie.db.profile.debugEnabled then -- prints regardless of "debugPrint" toggle
        Questie:Print("|cffffff00[WARNING]|r", ...)
    end
end

-- Global debug levels
-- When adding a new level here it MUST be assigned a corresponding number and name in
-- `debugLevel.values` of QuestieOptionsAdvanced.lua as well as text in Questie:Debug below
Questie.DEBUG_CRITICAL = 2 ^ 0
Questie.DEBUG_ELEVATED = 2 ^ 1
Questie.DEBUG_INFO = 2 ^ 2
Questie.DEBUG_DEVELOP = 2 ^ 3
Questie.DEBUG_SPAM = 2 ^ 4

function Questie:Debug(msgDebugLevel, ...)
    if (Questie.db.profile.debugEnabled) then
        local optionsDebugLevel = Questie.db.profile.debugLevel

        if (band(optionsDebugLevel, msgDebugLevel) == 0) or (not Questie.db.profile.debugEnabledPrint) then
            return
        end

        local prefix = ""
        if (band(msgDebugLevel, Questie.DEBUG_CRITICAL) ~= 0) then prefix = prefix.."|cff00f2e6[CRITICAL]|r" end
        if (band(msgDebugLevel, Questie.DEBUG_ELEVATED) ~= 0) then prefix = prefix.."|cffebf441[ELEVATED]|r" end
        if (band(msgDebugLevel, Questie.DEBUG_INFO) ~= 0) then prefix = prefix.."|cff00bc32[INFO]|r" end
        if (band(msgDebugLevel, Questie.DEBUG_DEVELOP) ~= 0) then prefix = prefix.."|cff7c83ff[DEVELOP]|r" end
        if (band(msgDebugLevel, Questie.DEBUG_SPAM) ~= 0) then prefix = prefix.."|cffff8484[SPAM]|r" end

        Questie:Print(prefix, ...)
    end
end

local _obsPath = QuestieLib.AddonPath.."Icons\\Obsidian\\"

Questie.classicIcons = {
    ["slay"] = QuestieLib.AddonPath.."Icons\\slay.blp",
    ["loot"] = QuestieLib.AddonPath.."Icons\\loot.blp",
    ["event"] = QuestieLib.AddonPath.."Icons\\event.blp",
    ["object"] = QuestieLib.AddonPath.."Icons\\object.blp",
    ["talk"] = QuestieLib.AddonPath.."Icons\\chatbubblegossipicon.blp",
    ["available"] = QuestieLib.AddonPath.."Icons\\available.blp",
    ["available_gray"] = QuestieLib.AddonPath.."Icons\\available_gray.blp",
    ["complete"] = QuestieLib.AddonPath.."Icons\\complete.blp",
    ["incomplete"] = QuestieLib.AddonPath.."Icons\\incomplete.blp",
    ["interact"] = QuestieLib.AddonPath.."Icons\\interact.blp",
    ["glow"] = QuestieLib.AddonPath.."Icons\\glow.blp",
    ["repeatable"] = QuestieLib.AddonPath.."Icons\\repeatable.blp",
    ["repeatable_complete"] = QuestieLib.AddonPath.."Icons\\repeatable_complete.blp",
    ["eventquest"] = QuestieLib.AddonPath.."Icons\\eventquest.blp",
    ["eventquest_complete"] = QuestieLib.AddonPath.."Icons\\eventquest_complete.blp",
    ["pvpquest"] = QuestieLib.AddonPath.."Icons\\pvpquest.blp",
    ["pvpquest_complete"] = QuestieLib.AddonPath.."Icons\\pvpquest_complete.blp",
    ["node"] = QuestieLib.AddonPath.."Icons\\node.tga",
    ["fav"] = QuestieLib.AddonPath.."Icons\\fav.tga",
    ["loot_mono"] = QuestieLib.AddonPath.."Icons\\loot_mono.tga",
    ["node_cut"] = QuestieLib.AddonPath.."Icons\\node_cut.tga",
    ["object_mono"] = QuestieLib.AddonPath.."Icons\\object_mono.tga",
    ["slay_mono"] = QuestieLib.AddonPath.."Icons\\slay_mono.tga",
    ["startend"] = QuestieLib.AddonPath.."Icons\\startend.tga",
    ["startendstart"] = QuestieLib.AddonPath.."Icons\\startendstart.tga",
}

Questie.obsidianIcons = {
    ["slay"] = _obsPath.."slay.tga",
    ["loot"] = _obsPath.."loot.tga",
    ["event"] = _obsPath.."event.tga",
    ["object"] = _obsPath.."object.tga",
    ["talk"] = _obsPath.."talk.tga",
    ["available"] = _obsPath.."available.tga",
    ["available_gray"] = _obsPath.."available_gray.tga",
    ["complete"] = _obsPath.."complete.tga",
    ["incomplete"] = _obsPath.."incomplete.tga",
    ["interact"] = _obsPath.."interact.tga",
    ["glow"] = _obsPath.."glow.tga",
    ["repeatable"] = _obsPath.."repeatable.tga",
    ["repeatable_complete"] = _obsPath.."repeatable_complete.tga",
    ["eventquest"] = _obsPath.."eventquest.tga",
    ["eventquest_complete"] = _obsPath.."eventquest_complete.tga",
    ["pvpquest"] = _obsPath.."pvpquest.tga",
    ["pvpquest_complete"] = _obsPath.."pvpquest_complete.tga",
    ["node"] = _obsPath.."node.tga",
    ["fav"] = _obsPath.."fav.tga",
    ["loot_mono"] = _obsPath.."loot_mono.tga",
    ["node_cut"] = _obsPath.."node_cut.tga",
    ["object_mono"] = _obsPath.."object_mono.tga",
    ["slay_mono"] = _obsPath.."slay_mono.tga",
    ["startend"] = _obsPath.."startend.tga",
    ["startendstart"] = _obsPath.."startendstart.tga",
}

Questie.icons = {
    ["slay"] = Questie.obsidianIcons["slay"],
    ["loot"] = Questie.obsidianIcons["loot"],
    ["event"] = Questie.obsidianIcons["event"],
    ["object"] = Questie.obsidianIcons["object"],
    ["talk"] = Questie.obsidianIcons["talk"],
    ["available"] = Questie.obsidianIcons["available"],
    ["available_gray"] = Questie.obsidianIcons["available_gray"],
    ["complete"] = Questie.obsidianIcons["complete"],
    ["incomplete"] = Questie.obsidianIcons["incomplete"],
    ["interact"] = Questie.obsidianIcons["interact"],
    ["glow"] = Questie.obsidianIcons["glow"],
    ["repeatable"] = Questie.obsidianIcons["repeatable"],
    ["repeatable_complete"] = Questie.obsidianIcons["repeatable_complete"],
    ["eventquest"] = Questie.obsidianIcons["eventquest"],
    ["eventquest_complete"] = Questie.obsidianIcons["eventquest_complete"],
    ["pvpquest"] = Questie.obsidianIcons["pvpquest"],
    ["pvpquest_complete"] = Questie.obsidianIcons["pvpquest_complete"],
    ["node"] = Questie.obsidianIcons["node"],
    ["player"] = "Interface\\WorldMap\\WorldMapPartyIcon",
    ["fav"] = Questie.obsidianIcons["fav"],
    ["faction_alliance"] = QuestieLib.AddonPath.."Icons\\icon_alliance.tga",
    ["faction_horde"] = QuestieLib.AddonPath.."Icons\\icon_horde.tga",
    ["loot_mono"] = Questie.obsidianIcons["loot_mono"],
    ["node_cut"] = Questie.obsidianIcons["node_cut"],
    ["object_mono"] = Questie.obsidianIcons["object_mono"],
    ["route"] = QuestieLib.AddonPath.."Icons\\route.tga",
    ["slay_mono"] = Questie.obsidianIcons["slay_mono"],
    ["sod_rune"] = QuestieLib.AddonPath.."Icons\\sod_rune.tga",
    ["startend"] = Questie.obsidianIcons["startend"],
    ["startendstart"] = Questie.obsidianIcons["startendstart"],
    ["tracker_clean"] = QuestieLib.AddonPath.."Icons\\tracker_clean.tga",
    ["tracker_close"] = QuestieLib.AddonPath.."Icons\\tracker_close.tga",
    ["tracker_database"] = QuestieLib.AddonPath.."Icons\\tracker_database.tga",
    ["tracker_giver"] = QuestieLib.AddonPath.."Icons\\tracker_giver.tga",
    ["tracker_quests"] = QuestieLib.AddonPath.."Icons\\tracker_quests.tga",
    ["tracker_search"] = QuestieLib.AddonPath.."Icons\\tracker_search.tga",
    ["tracker_settings"] = QuestieLib.AddonPath.."Icons\\tracker_settings.tga",
}

local _iconPathToKey = {}
for k, v in pairs(Questie.classicIcons) do
    _iconPathToKey[string.lower(v)] = k
end
for k, v in pairs(Questie.obsidianIcons) do
    _iconPathToKey[string.lower(v)] = k
end

local _profileIconFields = {
    "ICON_SLAY", "ICON_LOOT", "ICON_EVENT", "ICON_OBJECT", "ICON_TALK",
    "ICON_AVAILABLE", "ICON_AVAILABLE_GRAY", "ICON_COMPLETE", "ICON_INCOMPLETE",
    "ICON_GLOW", "ICON_REPEATABLE", "ICON_REPEATABLE_COMPLETE",
    "ICON_EVENTQUEST", "ICON_EVENTQUEST_COMPLETE",
    "ICON_PVPQUEST", "ICON_PVPQUEST_COMPLETE", "ICON_TYPE_INTERACT",
}

Questie.usedIcons = {}

Questie.ICON_TYPE_SLAY = 1
Questie.ICON_TYPE_LOOT = 2
Questie.ICON_TYPE_EVENT = 3
Questie.ICON_TYPE_OBJECT = 4
Questie.ICON_TYPE_TALK = 5
Questie.ICON_TYPE_AVAILABLE = 6
Questie.ICON_TYPE_AVAILABLE_GRAY = 7
Questie.ICON_TYPE_COMPLETE = 8
Questie.ICON_TYPE_GLOW = 9
Questie.ICON_TYPE_REPEATABLE = 10
Questie.ICON_TYPE_REPEATABLE_COMPLETE = 11
Questie.ICON_TYPE_INCOMPLETE = 12
Questie.ICON_TYPE_EVENTQUEST = 13
Questie.ICON_TYPE_EVENTQUEST_COMPLETE = 14
Questie.ICON_TYPE_PVPQUEST = 15
Questie.ICON_TYPE_PVPQUEST_COMPLETE = 16
Questie.ICON_TYPE_INTERACT = 17
Questie.ICON_TYPE_SODRUNE = 18

function Questie:IsObsidianIcons()
    if Questie.db and Questie.db.profile and Questie.db.profile.obsidianIcons == false then
        return false
    end
    return true
end

-- Load icon pathes from SavedVariables or set the default ones
function Questie:SetIcons()
    local useObs = Questie:IsObsidianIcons()
    local pack = useObs and Questie.obsidianIcons or Questie.classicIcons
    for k, v in pairs(pack) do
        Questie.icons[k] = v
    end

    -- Migrate/sync any SavedVariables ICON_* overrides pointing to the other built-in pack
    local prof = Questie.db and Questie.db.profile
    if prof then
        for i = 1, #_profileIconFields do
            local field = _profileIconFields[i]
            local cur = prof[field]
            if type(cur) == "string" then
                local key = _iconPathToKey[string.lower(cur)]
                if key and pack[key] then
                    prof[field] = pack[key]
                end
            end
        end
    end

    if TomTom and TomTom.ApplyIconPack then
        TomTom:ApplyIconPack(useObs)
    end
    if _G.LeaMapsLC and _G.LeaMapsLC.ApplyIconPack then
        _G.LeaMapsLC.ApplyIconPack(useObs)
    end
    if QuestieLoader and QuestieLoader.ImportModule then
        local ok, QM = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieMenu")
        if ok and QM and QM.ApplyIconPack then
            QM:ApplyIconPack(useObs)
        end
    end

    Questie.usedIcons[Questie.ICON_TYPE_SLAY] = Questie.db.profile.ICON_SLAY or Questie.icons["slay"]
    Questie.usedIcons[Questie.ICON_TYPE_LOOT] = Questie.db.profile.ICON_LOOT or Questie.icons["loot"]
    Questie.usedIcons[Questie.ICON_TYPE_EVENT] = Questie.db.profile.ICON_EVENT or Questie.icons["event"]
    Questie.usedIcons[Questie.ICON_TYPE_OBJECT] = Questie.db.profile.ICON_OBJECT or Questie.icons["object"]
    Questie.usedIcons[Questie.ICON_TYPE_TALK] = Questie.db.profile.ICON_TALK or Questie.icons["talk"]
    Questie.usedIcons[Questie.ICON_TYPE_AVAILABLE] = Questie.db.profile.ICON_AVAILABLE or Questie.icons["available"]
    Questie.usedIcons[Questie.ICON_TYPE_AVAILABLE_GRAY] = Questie.db.profile.ICON_AVAILABLE_GRAY or Questie.icons["available_gray"]
    Questie.usedIcons[Questie.ICON_TYPE_COMPLETE] = Questie.db.profile.ICON_COMPLETE or Questie.icons["complete"]
    Questie.usedIcons[Questie.ICON_TYPE_INCOMPLETE] = Questie.db.profile.ICON_INCOMPLETE or Questie.icons["incomplete"]
    Questie.usedIcons[Questie.ICON_TYPE_GLOW] = Questie.db.profile.ICON_GLOW or Questie.icons["glow"]
    Questie.usedIcons[Questie.ICON_TYPE_REPEATABLE] = Questie.db.profile.ICON_REPEATABLE or Questie.icons["repeatable"]
    Questie.usedIcons[Questie.ICON_TYPE_REPEATABLE_COMPLETE] = Questie.db.profile.ICON_REPEATABLE_COMPLETE or Questie.icons["repeatable_complete"]
    Questie.usedIcons[Questie.ICON_TYPE_EVENTQUEST] = Questie.db.profile.ICON_EVENTQUEST or Questie.icons["eventquest"]
    Questie.usedIcons[Questie.ICON_TYPE_EVENTQUEST_COMPLETE] = Questie.db.profile.ICON_EVENTQUEST_COMPLETE or Questie.icons["eventquest_complete"]
    Questie.usedIcons[Questie.ICON_TYPE_PVPQUEST] = Questie.db.profile.ICON_PVPQUEST or Questie.icons["pvpquest"]
    Questie.usedIcons[Questie.ICON_TYPE_PVPQUEST_COMPLETE] = Questie.db.profile.ICON_PVPQUEST_COMPLETE or Questie.icons["pvpquest_complete"]
    Questie.usedIcons[Questie.ICON_TYPE_INTERACT] = Questie.db.profile.ICON_TYPE_INTERACT or Questie.icons["interact"]
    Questie.usedIcons[Questie.ICON_TYPE_SODRUNE] = Questie.icons["sod_rune"]
end

function Questie:ApplyIconPack(useObsidian)
    if Questie.db and Questie.db.profile then
        Questie.db.profile.obsidianIcons = useObsidian and true or false
    end
    Questie:SetIcons()
    if QuestieLoader and QuestieLoader.ImportModule then
        local ok, QQ = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieQuest")
        if ok and QQ and QQ.SmoothReset then
            QQ:SmoothReset()
        end
    end
end

function Questie:GetIconNameFromPath(path)
    for k, v in pairs(Questie.icons) do
        if path == v then return k end
    end
end

Questie.LOWLEVEL_NONE = 1
Questie.LOWLEVEL_ALL = 2
Questie.LOWLEVEL_OFFSET = 3
Questie.LOWLEVEL_RANGE = 4

-- Start checking the game's cache.
QuestieValidateGameCache.StartCheck()
