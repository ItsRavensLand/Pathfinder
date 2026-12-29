
	----------------------------------------------------------------------
	-- 	Leatrix Maps 3.5.44 - WoW 3.3.5a Backport by Fivebuttons
	----------------------------------------------------------------------

	-- 10:Func, 20:Comm, 30:Evnt, 40:Panl

	-- Create global table
	_G.LeaMapsDB = _G.LeaMapsDB or {}

	-- Create local tables
	local LeaMapsLC, LeaMapsCB, LeaDropList, LeaConfigList, LeaLockList = {}, {}, {}, {}, {}
	_G.LeaMapsLC = LeaMapsLC  -- expose for Reveal.lua and other modules
	_G.LeaMapsCB = LeaMapsCB  -- expose for unified PathfinderHub settings

	-- Version
	LeaMapsLC["AddonVer"] = "3.5.44"

	-- Get locale table
	local ADDON_NAME, Leatrix_Maps = ...
	local void
	ADDON_NAME = ADDON_NAME or "Pathfinder"
	local L = Leatrix_Maps.L


	-- Check for addons
	if IsAddOnLoaded("ElvUI") then LeaMapsLC.ElvUI = unpack(ElvUI) end
	if IsAddOnLoaded("Carbonite") then LeaMapsLC.Carbonite = true end
	if IsAddOnLoaded("Demodal") then LeaMapsLC.Demodal = true end

	-- Set bindings translations
	_G.BINDING_NAME_LEATRIX_MAPS_GLOBAL_TOGGLE = L["Toggle panel"]

	----------------------------------------------------------------------
	-- 3.3.5 API Compatibility Layer
	----------------------------------------------------------------------

	-- ConvertRGBtoColorString does not exist in 3.3.5a
	local ConvertRGBtoColorString = _G.ConvertRGBtoColorString or function(color)
		return string.format("|cff%02x%02x%02x",
			math.floor((color.r or 0) * 255 + 0.5),
			math.floor((color.g or 0) * 255 + 0.5),
			math.floor((color.b or 0) * 255 + 0.5))
	end

	-- Zone name -> C_Map mapID lookup (for Icons data keyed by mapID)
	local zoneNameToMapID = {
		-- Eastern Kingdoms
		["Alterac Mountains"]    = 16,
		["Arathi Highlands"]     = 17,
		["Badlands"]             = 18,
		["Blasted Lands"]        = 20,
		["Burning Steppes"]      = 30,
		["Deadwind Pass"]        = 33,
		["Dun Morogh"]           = 28,
		["Duskwood"]             = 35,
		["Eastern Plaguelands"]  = 24,
		["Elwynn Forest"]        = 31,
		["Eversong Woods"]       = 463,
		["Ghostlands"]           = 464,
		["Hillsbrad Foothills"]  = 25,
		["Ironforge"]            = 342,
		["Isle of Quel'Danas"]   = 500,
		["Loch Modan"]           = 36,
		["Plaguelands: The Scarlet Enclave"] = 503,
		["Redridge Mountains"]   = 37,
		["Searing Gorge"]        = 29,
		["Silvermoon City"]      = 481,
		["Silverpine Forest"]    = 22,
		["Stormwind City"]       = 302,
		["Stranglethorn Vale"]   = 38,
		["Swamp of Sorrows"]     = 39,
		["The Hinterlands"]      = 27,
		["Tirisfal Glades"]      = 21,
		["Undercity"]            = 383,
		["Westfall"]             = 40,
		["Western Plaguelands"]  = 23,
		["Wetlands"]             = 41,
		-- Kalimdor
		["Ashenvale"]            = 44,
		["Azshara"]              = 182,
		["Azuremyst Isle"]       = 465,
		["Bloodmyst Isle"]       = 477,
		["Darkshore"]            = 43,
		["Darnassus"]            = 382,
		["Desolace"]             = 102,
		["Durotar"]              = 5,
		["Dustwallow Marsh"]     = 142,
		["Felwood"]              = 183,
		["Feralas"]              = 122,
		["Moonglade"]            = 242,
		["Mulgore"]              = 10,
		["Orgrimmar"]            = 322,
		["Silithus"]             = 262,
		["Stonetalon Mountains"] = 82,
		["Tanaris"]              = 162,
		["Teldrassil"]           = 42,
		["The Barrens"]          = 12,
		["The Exodar"]           = 472,
		["Thousand Needles"]     = 62,
		["Thunder Bluff"]        = 363,
		["Un'Goro Crater"]       = 202,
		["Winterspring"]         = 282,
		-- Outland
		["Blade's Edge Mountains"] = 476,
		["Hellfire Peninsula"]   = 466,
		["Nagrand"]              = 478,
		["Netherstorm"]          = 480,
		["Shadowmoon Valley"]    = 474,
		["Shattrath City"]       = 482,
		["Terokkar Forest"]      = 479,
		["Zangarmarsh"]          = 468,
		-- Northrend
		["Borean Tundra"]        = 487,
		["Crystalsong Forest"]   = 511,
		["Dalaran"]              = 505,
		["Dragonblight"]         = 489,
		["Grizzly Hills"]        = 491,
		["Howling Fjord"]        = 492,
		["Hrothgar's Landing"]   = 542,
		["Icecrown"]             = 493,
		["Sholazar Basin"]       = 494,
		["The Storm Peaks"]      = 496,
		["Wintergrasp"]          = 502,
		["Zul'Drak"]             = 497,
	}

	-- mapID -> {continent, zoneIndex} built dynamically from GetMapZones at login
	local mapIDToCZ = {}

	-- Get current map area ID using WotLK native API
	local function GetCurrentMapID()
		local areaID = GetCurrentMapAreaID()
		if areaID and areaID > 0 then
			return areaID
		end
		return nil
	end

	-- Navigate to a mapID (continent/zone expressed as C_Map IDs)
	local function NavigateToMapID(mapID)
		local cz = mapIDToCZ[mapID]
		if cz then
			SetMapZoom(cz[1], cz[2])
		end
	end

	-- Pin vertex colors for fallback (non-atlas) types
	local pinColors = {
		["Spirit"]   = {0.1, 0.9, 0.1},
		["Arrow"]    = {1.0, 0.9, 0.0},
	}

	-- Atlas texture and UVs from WDM (Classic) + Obsidian custom vector pack
	-- Format: {width, height, left, right, top, bottom, texture, hitWidth, hitHeight}
	local wdmAtlasTex = "Interface\\AddOns\\Pathfinder\\Leatrix_Maps\\textures\\objecticonsatlas"
	local arrowTex    = "Interface\\AddOns\\Pathfinder\\Leatrix_Maps\\textures\\ZoneCrossingArrow"
	local obsLeaPath  = "Interface\\AddOns\\Pathfinder\\Leatrix_Maps\\textures\\Obsidian\\"
	local flatTex     = "Interface\\ChatFrame\\ChatFrameBackground"
	local atlasIconDataClassic = {
		["Dungeon"]                     = {32, 32, 0.198242,  0.247070,  0.313477, 0.362305},
		["Raid"]                        = {32, 32, 0.198242,  0.247070,  0.364258, 0.413086},
		["TaxiNode_Alliance"]           = {21, 21, 0.534180,  0.565430,  0.535156, 0.566406},
		["TaxiNode_Horde"]              = {21, 21, 0.534180,  0.565430,  0.568359, 0.599609},
		["TaxiNode_Neutral"]            = {21, 21, 0.534180,  0.565430,  0.601562, 0.632812},
		["TaxiNode_Continent_Alliance"] = {28, 28, 0.778320,  0.840820,  0.127930, 0.190430},
		["TaxiNode_Continent_Horde"]    = {28, 28, 0.907227,  0.969727,  0.127930, 0.190430},
		["TaxiNode_Continent_Neutral"]  = {28, 28, 0.133789,  0.196289,  0.256836, 0.319336},
		["Spirit"]                      = {32, 32, 827/1024,  859/1024,  655/1024, 687/1024, "Interface\\AddOns\\Pathfinder\\Leatrix_Maps\\textures\\objecticonsatlas2"},
		-- Zone crossing arrows use their own texture (SetRotation discards SetTexCoord regions)
		["Arrow"]                       = {64, 64, 0, 1, 0, 1, arrowTex, 33, 39},
	}
	local atlasIconDataObsidian = {
		["Dungeon"]                     = {28, 28, 0, 1, 0, 1, obsLeaPath .. "Dungeon.tga"},
		["Raid"]                        = {30, 30, 0, 1, 0, 1, obsLeaPath .. "Raid.tga"},
		["TaxiNode_Alliance"]           = {22, 22, 0, 1, 0, 1, obsLeaPath .. "TaxiNode_Alliance.tga"},
		["TaxiNode_Horde"]              = {22, 22, 0, 1, 0, 1, obsLeaPath .. "TaxiNode_Horde.tga"},
		["TaxiNode_Neutral"]            = {22, 22, 0, 1, 0, 1, obsLeaPath .. "TaxiNode_Neutral.tga"},
		["TaxiNode_Continent_Alliance"] = {26, 26, 0, 1, 0, 1, obsLeaPath .. "TaxiNode_Continent_Alliance.tga"},
		["TaxiNode_Continent_Horde"]    = {26, 26, 0, 1, 0, 1, obsLeaPath .. "TaxiNode_Continent_Horde.tga"},
		["TaxiNode_Continent_Neutral"]  = {26, 26, 0, 1, 0, 1, obsLeaPath .. "TaxiNode_Continent_Neutral.tga"},
		["Spirit"]                      = {28, 28, 0, 1, 0, 1, obsLeaPath .. "Spirit.tga"},
		["Arrow"]                       = {64, 64, 0, 1, 0, 1, obsLeaPath .. "ZoneCrossingArrow.tga", 33, 39},
	}
	local atlasIconData = atlasIconDataObsidian

	-- Active pin texture objects (reused across refreshes)
	local activePins = {}
	local pinCounter = 0

	----------------------------------------------------------------------
	-- L00: Leatrix Maps
	----------------------------------------------------------------------

	-- Main function
	function LeaMapsLC:MainFunc()

		----------------------------------------------------------------------
		-- Build mapID -> {continent, zoneIndex} lookup dynamically
		----------------------------------------------------------------------

		-- Walk the zones by ID so this works on any client locale
		local mapIDToEnglish, localToEnglish = {}, {}
		for name, mapID in pairs(zoneNameToMapID) do mapIDToEnglish[mapID] = name end
		for cont = 1, 4 do
			for zi, zoneName in ipairs({GetMapZones(cont)}) do
				SetMapZoom(cont, zi)
				local mapID = GetCurrentMapAreaID()
				mapIDToCZ[mapID] = {cont, zi, zoneName}
				localToEnglish[zoneName] = mapIDToEnglish[mapID]
			end
		end
		SetMapToCurrentZone()

		----------------------------------------------------------------------
		-- Basic world map setup
		----------------------------------------------------------------------

		-- Handle open and close the map for sticky map frame
		if LeaMapsLC["UseDefaultMap"] == "Off" then
			table.insert(UISpecialFrames, "WorldMapFrame")
		end

		-- WorldMapBlobFrame is protected: detach it before combat and reattach after (as Mapster does)
		if WorldMapBlobFrame then
			local blob = WorldMapBlobFrame
			local blobDetached, blobShown, blobParent, blobScale, blobPoints
			local function noop() end
			local blobEvent = CreateFrame("Frame")
			blobEvent:RegisterEvent("PLAYER_REGEN_DISABLED")
			blobEvent:RegisterEvent("PLAYER_REGEN_ENABLED")
			blobEvent:SetScript("OnEvent", function(self, event)
				if event == "PLAYER_REGEN_DISABLED" and not blobDetached then
					blobDetached = true
					blobShown  = blob:IsShown()
					blobParent = blob:GetParent()
					blobScale  = blob:GetScale()
					blobPoints = {}
					for i = 1, blob:GetNumPoints() do
						blobPoints[i] = {blob:GetPoint(i)}
					end
					blob:Hide()
					blob:SetParent(UIParent)
					blob:ClearAllPoints()
					-- Dummy position off screen so blob calculations still work
					blob:SetPoint("TOP", UIParent, "BOTTOM")
					blob.Show = function() blobShown = true end
					blob.Hide = function() blobShown = false end
					blob.SetParent = function(_, parent) blobParent = parent end
					blob.SetScale = function(_, scale) blobScale = scale end
					blob.ClearAllPoints = noop
					blob.SetPoint = noop
					blob.SetAllPoints = noop
				elseif event == "PLAYER_REGEN_ENABLED" and blobDetached then
					blobDetached = nil
					blob.Show, blob.Hide, blob.SetParent, blob.SetScale = nil, nil, nil, nil
					blob.ClearAllPoints, blob.SetPoint, blob.SetAllPoints = nil, nil, nil
					blob:SetParent(blobParent)
					blob:SetScale(blobScale)
					blob:ClearAllPoints()
					for i = 1, #blobPoints do
						blob:SetPoint(unpack(blobPoints[i]))
					end
					blob.xRatio = nil -- force hit recalculations
					if blobShown then
						blob:Show()
						if WORLDMAP_SETTINGS and WORLDMAP_SETTINGS.selectedQuest then
							blob:DrawQuestBlob(WORLDMAP_SETTINGS.selectedQuestId, false)
							blob:DrawQuestBlob(WORLDMAP_SETTINGS.selectedQuestId, true)
						end
					end
				end
			end)
		end

		local customMap = LeaMapsLC["UseDefaultMap"] == "Off"

		-- Hide Track Quest checkbox (it's not needed)
		if WorldMapTrackQuest then
			WorldMapTrackQuest:ClearAllPoints()
			WorldMapTrackQuest.SetPoint = function() return end
			WorldMapTrackQuest:SetHitRectInsets(0, 0, 0, 0)
		end
		if WorldMapTrackQuestText then
			WorldMapTrackQuestText:SetText("")
		end

		-- Hide Quest Objectives checkbox (it's in the configuration panel)
		if WorldMapQuestShowObjectives then
			WorldMapQuestShowObjectives:SetHitRectInsets(0, 0, 0, 0)
			WorldMapQuestShowObjectives:ClearAllPoints()
			WorldMapQuestShowObjectives.SetPoint = function() return end
		end
		if WorldMapQuestShowObjectivesText then
			WorldMapQuestShowObjectivesText:SetText("")
		end

		-- Set full opacity (SetMapOpacity overrides this)
		WorldMapFrame:SetAlpha(1)

		-- Initialise map zoom feature (Leatrix_Maps_Zoom.lua)
		LeaMapsZoom.OnFirstLoad()

		-- Initialise fog-of-war reveal feature (Leatrix_Maps_Reveal.lua)
		LeaMapsFC.Setup()

		-- Unlock map frame
		if customMap and WorldMapTitleDropDown_ToggleLock then
			WorldMapTitleDropDown_ToggleLock()
		end

		-- Remove right-click from title bar
		if customMap and WorldMapTitleButton then
			WorldMapTitleButton:RegisterForClicks("LeftButtonDown")
		end

		-- Get player faction
		local playerFaction = UnitFactionGroup("player")

		-- Hide world map dropdown menus to prevent taint (replaced by our Obsidian Top Bar menus)
		if customMap or LeaMapsLC["ShowZoneMenu"] == "On" then
			local menuTempFrame = CreateFrame("FRAME")
			menuTempFrame:Hide()
			if WorldMapContinentDropDown then WorldMapContinentDropDown:SetParent(menuTempFrame) end
			if WorldMapZoneDropDown then WorldMapZoneDropDown:SetParent(menuTempFrame) end
			if WorldMapZoomOutButton then WorldMapZoomOutButton:SetParent(menuTempFrame) end
			if WorldMapZoneMinimapDropDown then WorldMapZoneMinimapDropDown:SetParent(menuTempFrame) end
			if WorldMapLevelDropDown then WorldMapLevelDropDown:SetParent(menuTempFrame) end
			if WorldMapLevelUpButton then WorldMapLevelUpButton:SetParent(menuTempFrame) end
			if WorldMapLevelDownButton then WorldMapLevelDownButton:SetParent(menuTempFrame) end
			if WorldMapZoomOutButton then WorldMapZoomOutButton:Hide() end
		end

		-- Hide magnifying glass
		if WorldMapMagnifyingGlassButton then WorldMapMagnifyingGlassButton:Hide() end

		----------------------------------------------------------------------
		-- Map appearance
		----------------------------------------------------------------------

		-- Suppress the world blackout overlay
		if BlackoutWorld then
			BlackoutWorld:Hide()
			hooksecurefunc(BlackoutWorld, "Show", BlackoutWorld.Hide)
		end

		-- Default map: keep UIParent visible around the large map (ElvUI's Smaller World Map handles this itself)
		local elvGeneral = LeaMapsLC.ElvUI and LeaMapsLC.ElvUI.global and LeaMapsLC.ElvUI.global.general
		if not customMap and not (elvGeneral and elvGeneral.smallerWorldMap) then
			-- Copy the panel layout like GetUIPanelWindowInfo so the windowed map still works as a panel
			if not WorldMapFrame:GetAttribute("UIPanelLayout-defined") then
				WorldMapFrame:SetAttribute("UIPanelLayout-defined", true)
				for name, value in pairs(UIPanelWindows["WorldMapFrame"] or {}) do
					WorldMapFrame:SetAttribute("UIPanelLayout-" .. name, value)
				end
				WorldMapFrame:SetAttribute("UIPanelLayout-enabled", true)
			end
			-- Large map must sit above the action bars; windowed map uses Blizzard's strata
			local windowedStrata = WorldMapFrame:GetFrameStrata()
			local function SetMapStrata(strata)
				WorldMapFrame:SetFrameStrata(strata)
				-- SetFrameStrata cascades to children; tooltips must stay on top
				for _, tip in ipairs({WorldMapTooltip, WorldMapCompareTooltip1, WorldMapCompareTooltip2, WorldMapCompareTooltip3}) do
					tip:SetFrameStrata("TOOLTIP")
				end
			end
			local pendingDetachLarge = false
			local detachLargeRegenFrame
			local function DetachLargeMap()
				if WORLDMAP_SETTINGS.size ~= WORLDMAP_WINDOWED_SIZE then
					if InCombatLockdown() then
						pendingDetachLarge = true
						if not detachLargeRegenFrame then
							detachLargeRegenFrame = CreateFrame("Frame")
							detachLargeRegenFrame:SetScript("OnEvent", function(self)
								self:UnregisterEvent("PLAYER_REGEN_ENABLED")
								if pendingDetachLarge then
									pendingDetachLarge = false
									DetachLargeMap()
								end
							end)
						end
						detachLargeRegenFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
						return
					end
					WorldMapFrame:SetAttribute("UIPanelLayout-area", nil)
					WorldMapFrame:SetAttribute("UIPanelLayout-allowOtherPanels", true)
					-- The fullscreen map grabs the keyboard, which blocks movement
					WorldMapFrame:EnableKeyboard(false)
					SetMapStrata("FULLSCREEN")
				end
			end
			hooksecurefunc("WorldMap_ToggleSizeUp", DetachLargeMap)
			hooksecurefunc("WorldMap_ToggleSizeDown", function() SetMapStrata(windowedStrata) end)
			DetachLargeMap()
			-- Without a panel area, Escape closes the map through UISpecialFrames
			table.insert(UISpecialFrames, "WorldMapFrame")
		end

		if customMap then

		-- Permanently hide title button + zone-name label; block re-show hooks
		local function PermanentlyHide(f)
			if f then f:Hide(); f.Show = function() end end
		end
		PermanentlyHide(WorldMapTitleButton)
		PermanentlyHide(WorldMapFrameTitle)

		-- Hide the mini-map stone-border frames and prevent Blizzard restoring them
		PermanentlyHide(WorldMapFrameMiniBorderLeft)
		PermanentlyHide(WorldMapFrameMiniBorderRight)

		-- Hide the maximize button (map is always windowed, matching TBC Classic behaviour)
		PermanentlyHide(WorldMapFrameSizeUpButton)

		-- Kill all default Blizzard decorations on the frame layers
		WorldMapFrame:DisableDrawLayer("BACKGROUND")
		WorldMapFrame:DisableDrawLayer("ARTWORK")
		WorldMapFrame:DisableDrawLayer("OVERLAY")

		-- Hide Blizzard's old close button (replaced by Obsidian close button in PathfinderMapTopBar)
		PermanentlyHide(WorldMapFrameCloseButton)

		end

		----------------------------------------------------------------------
		-- Obsidian World Map Shell (Unified Top Bar + Bottom Bar + Border)
		----------------------------------------------------------------------

		local OBS_WHITE = "Interface\\Buttons\\WHITE8X8"
		local OBS_MEDIA = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Leatrix_Maps\\textures\\Obsidian\\"
		local OBS_SHELL_BD = {
			bgFile   = OBS_WHITE,
			edgeFile = OBS_WHITE,
			tile     = false,
			edgeSize = 1,
			insets   = { left = 0, right = 0, top = 0, bottom = 0 },
		}

		local _obsMapFont = nil
		local function GetObsMapFont()
			if _obsMapFont then return _obsMapFont end
			if _G.ElvUI and type(_G.ElvUI) == "table" then
				local E = _G.ElvUI[1]
				if E and E.media and E.media.normFont then
					_obsMapFont = E.media.normFont
					return _obsMapFont
				end
			end
			local probe = UIParent:CreateFontString(nil, "OVERLAY")
			if probe:SetFont("Interface\\AddOns\\ElvUI\\Media\\Fonts\\PTSansNarrow.ttf", 12, "") then
				probe:Hide()
				_obsMapFont = "Interface\\AddOns\\ElvUI\\Media\\Fonts\\PTSansNarrow.ttf"
				return _obsMapFont
			end
			probe:Hide()
			_obsMapFont = "Fonts\\ARIALN.TTF"
			return _obsMapFont
		end

		local function SetObsMapFont(fs, size)
			fs:SetFont(GetObsMapFont(), size or 12, "")
			fs:SetShadowOffset(1, -1)
			fs:SetShadowColor(0, 0, 0, 0.85)
		end

		local function GetObsClassRGB()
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

		local MAP_TOP_H = 34
		local MAP_BOT_H = 30

		local mapTopBar = CreateFrame("Frame", "PathfinderMapTopBar", WorldMapScrollFrame)
		mapTopBar:SetHeight(MAP_TOP_H)
		mapTopBar:SetPoint("BOTTOMLEFT", WorldMapScrollFrame, "TOPLEFT", 0, 0)
		mapTopBar:SetPoint("BOTTOMRIGHT", WorldMapScrollFrame, "TOPRIGHT", 0, 0)
		mapTopBar:SetFrameStrata("FULLSCREEN_DIALOG")
		mapTopBar:SetFrameLevel((WorldMapScrollFrame:GetFrameLevel() or 10) + 120)
		mapTopBar:EnableMouse(true)
		mapTopBar:SetBackdrop(OBS_SHELL_BD)
		mapTopBar:SetBackdropColor(0.042, 0.046, 0.062, 0.98)
		mapTopBar:SetBackdropBorderColor(0.14, 0.15, 0.20, 1)

		local topGrad = mapTopBar:CreateTexture(nil, "BACKGROUND")
		topGrad:SetPoint("TOPLEFT", 1, -1)
		topGrad:SetPoint("BOTTOMRIGHT", -1, 1)
		topGrad:SetTexture(OBS_WHITE)
		topGrad:SetGradientAlpha("VERTICAL", 0.032, 0.036, 0.050, 0.97, 0.068, 0.074, 0.098, 0.98)

		local topGlow = mapTopBar:CreateTexture(nil, "BORDER")
		topGlow:SetHeight(24)
		topGlow:SetPoint("TOPLEFT", 1, -1)
		topGlow:SetPoint("TOPRIGHT", -1, -1)
		topGlow:SetTexture(OBS_WHITE)
		mapTopBar._glow = topGlow

		local topAccent = mapTopBar:CreateTexture(nil, "OVERLAY")
		topAccent:SetHeight(2)
		topAccent:SetPoint("TOPLEFT", 0, 0)
		topAccent:SetPoint("TOPRIGHT", 0, 0)
		topAccent:SetTexture(OBS_WHITE)
		mapTopBar._accentLine = topAccent

		-- Drag anywhere on empty Top Bar space to move the unlocked World Map
		mapTopBar:RegisterForDrag("LeftButton")
		mapTopBar:SetScript("OnDragStart", function()
			if LeaMapsLC["UnlockMapFrame"] == "On" and
			   WORLDMAP_SETTINGS and WORLDMAP_SETTINGS.size == WORLDMAP_WINDOWED_SIZE then
				WorldMapFrame:StartMoving()
			end
		end)
		mapTopBar:SetScript("OnDragStop", function()
			WorldMapFrame:StopMovingOrSizing()
			WorldMapFrame:SetUserPlaced(false)
			LeaMapsLC["MapPosA"], void, LeaMapsLC["MapPosR"], LeaMapsLC["MapPosX"], LeaMapsLC["MapPosY"] = WorldMapFrame:GetPoint()
			if WorldMapTitleButton_OnDragStop then WorldMapTitleButton_OnDragStop() end
		end)

		local mapBottomBar = CreateFrame("Frame", "PathfinderMapBottomBar", WorldMapScrollFrame)
		mapBottomBar:SetHeight(MAP_BOT_H)
		mapBottomBar:SetPoint("TOPLEFT", WorldMapScrollFrame, "BOTTOMLEFT", 0, 0)
		mapBottomBar:SetPoint("TOPRIGHT", WorldMapScrollFrame, "BOTTOMRIGHT", 0, 0)
		mapBottomBar:SetFrameStrata("FULLSCREEN_DIALOG")
		mapBottomBar:SetFrameLevel((WorldMapScrollFrame:GetFrameLevel() or 10) + 120)
		mapBottomBar:EnableMouse(true)
		mapBottomBar:SetBackdrop(OBS_SHELL_BD)
		mapBottomBar:SetBackdropColor(0.038, 0.042, 0.056, 0.98)
		mapBottomBar:SetBackdropBorderColor(0.14, 0.15, 0.20, 1)

		local botGrad = mapBottomBar:CreateTexture(nil, "BACKGROUND")
		botGrad:SetPoint("TOPLEFT", 1, -1)
		botGrad:SetPoint("BOTTOMRIGHT", -1, 1)
		botGrad:SetTexture(OBS_WHITE)
		botGrad:SetGradientAlpha("VERTICAL", 0.028, 0.031, 0.044, 0.98, 0.056, 0.062, 0.082, 0.98)

		-- Crisp 2px Obsidian outer shell framing Top Bar + Map Canvas + Bottom Bar as one window
		local mapOuterShell = WorldMapScrollFrame:CreateTexture(nil, "BACKGROUND")
		mapOuterShell:SetPoint("TOPLEFT", mapTopBar, "TOPLEFT", -2, 2)
		mapOuterShell:SetPoint("BOTTOMRIGHT", mapBottomBar, "BOTTOMRIGHT", 2, -2)
		mapOuterShell:SetTexture(OBS_WHITE)
		mapOuterShell:SetVertexColor(0.03, 0.035, 0.048, 0.96)

		-- Top Bar Right Utility Cluster: Close (x), Pathfinder Settings (PF), Questie Menu (?)
		local function MakeTopIconBtn(w, h, hoverR, hoverG, hoverB, hoverA)
			local b = CreateFrame("Button", nil, mapTopBar)
			b:SetSize(w, h)
			b:SetFrameStrata("FULLSCREEN_DIALOG")
			b:SetFrameLevel(mapTopBar:GetFrameLevel() + 5)
			local bg = b:CreateTexture(nil, "BACKGROUND")
			bg:SetAllPoints(b)
			bg:SetTexture(OBS_WHITE)
			bg:SetVertexColor(1, 1, 1, 0.04)
			b._bg = bg
			local bd = b:CreateTexture(nil, "BORDER")
			bd:SetPoint("TOPLEFT", -1, 1)
			bd:SetPoint("BOTTOMRIGHT", 1, -1)
			bd:SetTexture(OBS_WHITE)
			bd:SetVertexColor(0.16, 0.18, 0.24, 0.65)
			b._bd = bd
			b:SetScript("OnEnter", function(self)
				self._bg:SetVertexColor(hoverR or 1, hoverG or 1, hoverB or 1, hoverA or 0.14)
				if self._onEnterExtra then self._onEnterExtra(self) end
			end)
			b:SetScript("OnLeave", function(self)
				self._bg:SetVertexColor(1, 1, 1, 0.04)
				if self._onLeaveExtra then self._onLeaveExtra(self) end
			end)
			return b
		end

		local obsCloseBtn = MakeTopIconBtn(26, 24, 0.86, 0.22, 0.26, 0.72)
		obsCloseBtn:SetPoint("RIGHT", mapTopBar, "RIGHT", -6, 0)
		local closeIco = obsCloseBtn:CreateTexture(nil, "OVERLAY")
		closeIco:SetSize(13, 13)
		closeIco:SetPoint("CENTER", 0, 0)
		closeIco:SetTexture(OBS_MEDIA .. "CloseX.tga")
		closeIco:SetVertexColor(0.76, 0.80, 0.88, 1)
		obsCloseBtn._onEnterExtra = function() closeIco:SetVertexColor(1, 1, 1, 1) end
		obsCloseBtn._onLeaveExtra = function() closeIco:SetVertexColor(0.76, 0.80, 0.88, 1) end
		obsCloseBtn:SetScript("OnClick", function()
			if HideUIPanel and WorldMapFrame then
				HideUIPanel(WorldMapFrame)
			end
			if WorldMapFrame and WorldMapFrame:IsShown() then
				WorldMapFrame:Hide()
			end
		end)

		local obsHubBtn = MakeTopIconBtn(34, 24, 0.28, 0.74, 0.98, 0.22)
		obsHubBtn:SetPoint("RIGHT", obsCloseBtn, "LEFT", -6, 0)
		local hubFs = obsHubBtn:CreateFontString(nil, "OVERLAY")
		SetObsMapFont(hubFs, 12)
		hubFs:SetPoint("CENTER", 0, 0)
		hubFs:SetText("PF")
		hubFs:SetTextColor(0.84, 0.88, 0.96)
		obsHubBtn._onEnterExtra = function(self)
			hubFs:SetTextColor(1, 1, 1)
			GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
			GameTooltip:ClearLines()
			GameTooltip:AddLine("Pathfinder Settings", 1, 0.85, 0.2)
			GameTooltip:AddLine("Left-Click: Open unified Pathfinder Hub (/pf)", 0.75, 0.88, 1)
			GameTooltip:SetFrameStrata("TOOLTIP")
			GameTooltip:Show()
		end
		obsHubBtn._onLeaveExtra = function()
			hubFs:SetTextColor(0.84, 0.88, 0.96)
			GameTooltip:Hide()
		end
		obsHubBtn:SetScript("OnClick", function()
			if _G.PathfinderHub and _G.PathfinderHub.Toggle then
				_G.PathfinderHub:Toggle()
			end
		end)

		local obsQuestieBtn = MakeTopIconBtn(26, 24, 0.95, 0.78, 0.22, 0.22)
		obsQuestieBtn:SetPoint("RIGHT", obsHubBtn, "LEFT", -6, 0)
		obsQuestieBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		local qIco = obsQuestieBtn:CreateTexture(nil, "ARTWORK")
		qIco:SetSize(16, 16)
		qIco:SetPoint("CENTER", 0, 0)
		qIco:SetTexture((Questie and Questie.icons and Questie.icons["complete"]) or ("Interface\\AddOns\\" .. ADDON_NAME .. "\\Icons\\Obsidian\\complete.tga"))
		obsQuestieBtn._ico = qIco
		obsQuestieBtn._onEnterExtra = function(self)
			GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
			GameTooltip:ClearLines()
			GameTooltip:AddLine("Questie & Townsfolk Menu", 1, 0.85, 0.2)
			GameTooltip:AddLine("Left-Click: Townsfolk / Vendors / Trainers", 0.4, 1.0, 0.5)
			GameTooltip:AddLine("Right-Click: Toggle Questie Map Icons", 0.4, 0.85, 1.0)
			GameTooltip:SetFrameStrata("TOOLTIP")
			GameTooltip:Show()
		end
		obsQuestieBtn._onLeaveExtra = function() GameTooltip:Hide() end
		obsQuestieBtn:SetScript("OnClick", function(_, mouseBtn)
			if mouseBtn == "RightButton" then
				if Questie and Questie.db and Questie.db.profile and QuestieLoader then
					Questie.db.profile.enabled = not Questie.db.profile.enabled
					local ok, QQ = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieQuest")
					if ok and QQ and QQ.ToggleNotes then QQ:ToggleNotes(Questie.db.profile.enabled) end
				end
			else
				if QuestieLoader then
					local ok, QM = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieMenu")
					if ok and QM and QM.Show then QM:Show() end
				end
			end
		end)

		local function RefreshObsMapAccent()
			local r, g, b = GetObsClassRGB()
			topAccent:SetVertexColor(r, g, b, 0.95)
			topGlow:SetGradientAlpha("VERTICAL", r, g, b, 0.0, r, g, b, 0.14)
			if qIco and Questie and Questie.icons and Questie.icons["complete"] then
				qIco:SetTexture(Questie.icons["complete"])
			end
		end
		RefreshObsMapAccent()
		WorldMapFrame:HookScript("OnShow", RefreshObsMapAccent)

		_G.PathfinderMapTopBar = mapTopBar
		_G.PathfinderMapBottomBar = mapBottomBar

		----------------------------------------------------------------------
		-- Show objectives
		----------------------------------------------------------------------

		local function DoShowObjectivesFunc()
			if LeaMapsLC["ShowObjectives"] == "On" then
				SetCVar("questPOI", "1")
			else
				SetCVar("questPOI", "0")
			end
		end

		LeaMapsCB["ShowObjectives"]:HookScript("OnClick", DoShowObjectivesFunc)
		DoShowObjectivesFunc()

		----------------------------------------------------------------------
		-- Obsidian World Map Navigation Breadcrumb Bar (Continent > Zone > Floor)
		----------------------------------------------------------------------

		if LeaMapsLC["ShowZoneMenu"] == "On" then
			L["Eastern Kingdoms"] = POSTMASTER_PIPE_EASTERNKINGDOMS or "Eastern Kingdoms"
			L["Kalimdor"] = POSTMASTER_PIPE_KALIMDOR or "Kalimdor"
			L["Outland"] = POSTMASTER_PIPE_OUTLAND or "Outland"
			L["Northrend"] = POSTMASTER_PIPE_NORTHREND or "Northrend"

			if not customMap and WorldMapFrameTitle then WorldMapFrameTitle:SetAlpha(0) end

			local function BuildContinentZones(continentIndex, continentName)
				local t = {}
				local zones = {GetMapZones(continentIndex)}
				for zi, zoneName in ipairs(zones) do
					tinsert(t, { label = zoneName, continent = continentIndex, zoneindex = zi })
				end
				table.sort(t, function(a, b) return a.label < b.label end)
				tinsert(t, 1, { label = continentName .. " (Continent)", shortLabel = continentName, continent = continentIndex, zoneindex = 0 })
				return t
			end

			local zoneTables = {
				[1] = BuildContinentZones(1, L["Kalimdor"]),
				[2] = BuildContinentZones(2, L["Eastern Kingdoms"]),
				[3] = BuildContinentZones(3, L["Outland"]),
				[4] = BuildContinentZones(4, L["Northrend"]),
			}

			local continentItems = {
				{ label = L["Eastern Kingdoms"], continent = 2 },
				{ label = L["Kalimdor"],         continent = 1 },
				{ label = L["Outland"],          continent = 3 },
				{ label = L["Northrend"],        continent = 4 },
			}

			-- Shared sleek Obsidian glass dropdown popup list (auto 2-column for long zone lists)
			local dropList = CreateFrame("Frame", "PathfinderMapDropList", mapTopBar)
			dropList:SetFrameStrata("FULLSCREEN_DIALOG")
			dropList:SetFrameLevel(mapTopBar:GetFrameLevel() + 40)
			dropList:EnableMouse(true)
			dropList:SetClampedToScreen(true)
			dropList:SetBackdrop(OBS_SHELL_BD)
			dropList:SetBackdropColor(0.042, 0.046, 0.062, 0.98)
			dropList:SetBackdropBorderColor(0.18, 0.20, 0.26, 1)
			dropList:Hide()

			local dlAccent = dropList:CreateTexture(nil, "OVERLAY")
			dlAccent:SetHeight(2)
			dlAccent:SetPoint("TOPLEFT", 0, 0)
			dlAccent:SetPoint("TOPRIGHT", 0, 0)
			dlAccent:SetTexture(OBS_WHITE)
			dropList._accent = dlAccent

			local dropButtons = {}
			local activeDropOwner = nil

			local function CloseDropList()
				dropList:Hide()
				if activeDropOwner and activeDropOwner._setOpen then
					activeDropOwner:_setOpen(false)
				end
				activeDropOwner = nil
			end

			local function OpenDropList(ownerBtn, items, selectedIdx, onSelect)
				if dropList:IsShown() and activeDropOwner == ownerBtn then
					CloseDropList()
					return
				end
				CloseDropList()
				if not items or #items == 0 then return end

				activeDropOwner = ownerBtn
				if ownerBtn._setOpen then ownerBtn:_setOpen(true) end

				local r, g, b = GetObsClassRGB()
				dlAccent:SetVertexColor(r, g, b, 0.95)

				local count = #items
				local cols = (count > 16) and 2 or 1
				local rows = math.ceil(count / cols)
				local colW = (cols == 2) and 196 or math.max(ownerBtn:GetWidth(), 184)
				local rowH = 22
				local padX, padY = 6, 8

				for i = 1, count do
					local item = items[i]
					local btn = dropButtons[i]
					if not btn then
						btn = CreateFrame("Button", nil, dropList)
						btn:SetFrameStrata("FULLSCREEN_DIALOG")
						local bg = btn:CreateTexture(nil, "BACKGROUND")
						bg:SetAllPoints(btn)
						bg:SetTexture(OBS_WHITE)
						bg:SetVertexColor(1, 1, 1, 0)
						btn._bg = bg

						local bar = btn:CreateTexture(nil, "ARTWORK")
						bar:SetSize(3, 12)
						bar:SetPoint("LEFT", 4, 0)
						bar:SetTexture(OBS_WHITE)
						bar:Hide()
						btn._bar = bar

						local fs = btn:CreateFontString(nil, "OVERLAY")
						SetObsMapFont(fs, 12)
						fs:SetPoint("LEFT", 12, 0)
						fs:SetPoint("RIGHT", -6, 0)
						fs:SetJustifyH("LEFT")
						fs:SetWordWrap(false)
						btn._fs = fs

						btn:SetScript("OnEnter", function(self)
							local cr, cg, cb = GetObsClassRGB()
							self._bg:SetVertexColor(cr, cg, cb, 0.20)
							self._fs:SetTextColor(1, 1, 1)
						end)
						btn:SetScript("OnLeave", function(self)
							if self._selected then
								local cr, cg, cb = GetObsClassRGB()
								self._bg:SetVertexColor(cr, cg, cb, 0.10)
								self._fs:SetTextColor(1, 1, 1)
							else
								self._bg:SetVertexColor(1, 1, 1, 0)
								self._fs:SetTextColor(0.80, 0.84, 0.90)
							end
						end)
						dropButtons[i] = btn
					end

					local col = math.floor((i - 1) / rows)
					local row = (i - 1) % rows
					btn:SetSize(colW - 4, rowH)
					btn:SetFrameLevel(dropList:GetFrameLevel() + 2)
					btn:ClearAllPoints()
					btn:SetPoint("TOPLEFT", dropList, "TOPLEFT", padX + col * colW, -(padY + row * rowH))

					btn._fs:SetText(item.label or "")
					btn._selected = (i == selectedIdx)
					if btn._selected then
						btn._bg:SetVertexColor(r, g, b, 0.10)
						btn._bar:SetVertexColor(r, g, b, 0.95)
						btn._bar:Show()
						btn._fs:SetTextColor(1, 1, 1)
					else
						btn._bg:SetVertexColor(1, 1, 1, 0)
						btn._bar:Hide()
						btn._fs:SetTextColor(0.80, 0.84, 0.90)
					end

					local capturedIdx, capturedItem = i, item
					btn:SetScript("OnClick", function()
						CloseDropList()
						onSelect(capturedIdx, capturedItem)
					end)
					btn:Show()
				end

				for i = count + 1, #dropButtons do
					dropButtons[i]:Hide()
				end

				dropList:SetSize(padX * 2 + cols * colW, padY * 2 + rows * rowH)
				dropList:ClearAllPoints()
				dropList:SetPoint("TOPLEFT", ownerBtn, "BOTTOMLEFT", 0, -4)
				dropList:SetFrameLevel(mapTopBar:GetFrameLevel() + 40)
				dropList:Show()
			end

			local function MakeNavPill(width)
				local b = CreateFrame("Button", nil, mapTopBar)
				b:SetSize(width, 24)
				b:SetFrameStrata("FULLSCREEN_DIALOG")
				b:SetFrameLevel(mapTopBar:GetFrameLevel() + 5)
				b:SetBackdrop(OBS_SHELL_BD)
				b:SetBackdropColor(1, 1, 1, 0.04)
				b:SetBackdropBorderColor(0.18, 0.20, 0.26, 0.85)

				local ul = b:CreateTexture(nil, "OVERLAY")
				ul:SetHeight(2)
				ul:SetPoint("BOTTOMLEFT", 1, 0)
				ul:SetPoint("BOTTOMRIGHT", -1, 0)
				ul:SetTexture(OBS_WHITE)
				ul:Hide()
				b._ul = ul

				local chev = b:CreateTexture(nil, "OVERLAY")
				chev:SetSize(12, 12)
				chev:SetPoint("RIGHT", -7, 0)
				chev:SetTexture(OBS_MEDIA .. "ChevronDown.tga")
				chev:SetVertexColor(0.60, 0.65, 0.76, 1)
				b._chev = chev

				local fs = b:CreateFontString(nil, "OVERLAY")
				SetObsMapFont(fs, 12.5)
				fs:SetPoint("LEFT", 10, 0)
				fs:SetPoint("RIGHT", chev, "LEFT", -6, 0)
				fs:SetJustifyH("LEFT")
				fs:SetWordWrap(false)
				fs:SetTextColor(0.92, 0.95, 0.99)
				b._fs = fs

				function b:_setOpen(open)
					self._open = open
					local r, g, bc = GetObsClassRGB()
					if open then
						self:SetBackdropColor(r, g, bc, 0.16)
						self:SetBackdropBorderColor(r, g, bc, 0.85)
						self._ul:SetVertexColor(r, g, bc, 0.95)
						self._ul:Show()
						self._chev:SetVertexColor(1, 1, 1, 1)
					else
						self:SetBackdropColor(1, 1, 1, 0.04)
						self:SetBackdropBorderColor(0.18, 0.20, 0.26, 0.85)
						self._ul:Hide()
						self._chev:SetVertexColor(0.60, 0.65, 0.76, 1)
					end
				end

				b:SetScript("OnEnter", function(self)
					if not self._open then
						local r, g, bc = GetObsClassRGB()
						self:SetBackdropColor(1, 1, 1, 0.09)
						self:SetBackdropBorderColor(r, g, bc, 0.55)
						self._chev:SetVertexColor(0.92, 0.95, 1, 1)
					end
				end)
				b:SetScript("OnLeave", function(self)
					if not self._open then
						self:SetBackdropColor(1, 1, 1, 0.04)
						self:SetBackdropBorderColor(0.18, 0.20, 0.26, 0.85)
						self._chev:SetVertexColor(0.60, 0.65, 0.76, 1)
					end
				end)
				return b
			end

			local function MakeSep(anchorTo)
				local sep = mapTopBar:CreateFontString(nil, "OVERLAY")
				SetObsMapFont(sep, 13)
				sep:SetPoint("LEFT", anchorTo, "RIGHT", 6, 0)
				sep:SetText("/")
				sep:SetTextColor(0.34, 0.38, 0.48)
				return sep
			end

			local contPill = MakeNavPill(168)
			contPill:SetPoint("LEFT", mapTopBar, "LEFT", 8, 0)

			local sep1 = MakeSep(contPill)
			local zonePill = MakeNavPill(218)
			zonePill:SetPoint("LEFT", sep1, "RIGHT", 6, 0)

			local sep2 = MakeSep(zonePill)
			local floorPill = MakeNavPill(190)
			floorPill:SetPoint("LEFT", sep2, "RIGHT", 6, 0)

			-- Quick "My Zone" Crosshair button right after the active breadcrumb
			local myZoneBtn = MakeTopIconBtn(24, 24, 0.28, 0.88, 0.55, 0.24)
			local mzIco = myZoneBtn:CreateTexture(nil, "OVERLAY")
			mzIco:SetSize(14, 14)
			mzIco:SetPoint("CENTER", 0, 0)
			mzIco:SetTexture(OBS_MEDIA .. "Crosshair.tga")
			mzIco:SetVertexColor(0.72, 0.78, 0.88, 1)
			myZoneBtn._onEnterExtra = function(self)
				mzIco:SetVertexColor(0.45, 0.98, 0.68, 1)
				GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
				GameTooltip:ClearLines()
				GameTooltip:AddLine("Center on My Zone", 1, 0.85, 0.2)
				GameTooltip:AddLine("Click to jump back to your current location", 0.75, 0.88, 1)
				GameTooltip:SetFrameStrata("TOOLTIP")
				GameTooltip:Show()
			end
			myZoneBtn._onLeaveExtra = function()
				mzIco:SetVertexColor(0.72, 0.78, 0.88, 1)
				GameTooltip:Hide()
			end
			myZoneBtn:SetScript("OnClick", function()
				CloseDropList()
				SetMapToCurrentZone()
			end)

			local curContIdx = 4
			local curZoneList = zoneTables[4]
			local curZoneIdx = 1
			local curFloorItems = {}
			local curFloorIdx = 1

			local function BuildFloorList()
				local items = {}
				local numLevels = GetNumDungeonMapLevels and GetNumDungeonMapLevels() or 0
				if numLevels <= 0 then return items, 0 end
				local mapname = strupper(GetMapInfo() or "")
				local usesTerrain = DungeonUsesTerrainMap and DungeonUsesTerrainMap()
				for i = 1, numLevels do
					local fn = usesTerrain and (i - 1) or i
					local fname = _G["DUNGEON_FLOOR_" .. mapname .. fn] or format(FLOOR_NUMBER or "Floor %d", i)
					tinsert(items, { label = fname, level = i })
				end
				return items, (GetCurrentMapDungeonLevel and GetCurrentMapDungeonLevel() or 1)
			end

			local function SyncNavBreadcrumbs()
				CloseDropList()
				local curCont = GetCurrentMapContinent and GetCurrentMapContinent() or 0
				local curZone = GetCurrentMapZone and GetCurrentMapZone() or 0

				-- Match continent
				curContIdx = nil
				for i, ci in ipairs(continentItems) do
					if ci.continent == curCont then
						curContIdx = i
						contPill._fs:SetText(ci.label)
						break
					end
				end
				if not curContIdx then
					if curCont == 0 then
						contPill._fs:SetText("Azeroth")
					elseif curCont == -1 then
						contPill._fs:SetText("Cosmic")
					else
						contPill._fs:SetText("World")
					end
				end

				-- Match zone
				curZoneList = zoneTables[curCont]
				curZoneIdx = 1
				if curZoneList then
					local matched = false
					for i, zi in ipairs(curZoneList) do
						if zi.continent == curCont and zi.zoneindex == curZone then
							curZoneIdx = i
							zonePill._fs:SetText(zi.shortLabel or zi.label)
							matched = true
							break
						end
					end
					if not matched then
						local mapName = GetMapInfo and GetMapInfo()
						zonePill._fs:SetText(mapName and mapName ~= "" and mapName or "---")
					end
					zonePill:Enable()
					zonePill:SetAlpha(1)
				else
					zonePill._fs:SetText("---")
					zonePill:Disable()
					zonePill:SetAlpha(0.45)
				end

				-- Match dungeon / city floors (Dalaran, ICC, Naxx, etc.)
				curFloorItems, curFloorIdx = BuildFloorList()
				myZoneBtn:ClearAllPoints()
				if #curFloorItems > 0 then
					local activeFloor = curFloorItems[curFloorIdx] or curFloorItems[1]
					floorPill._fs:SetText(activeFloor.label)
					sep2:Show()
					floorPill:Show()
					myZoneBtn:SetPoint("LEFT", floorPill, "RIGHT", 8, 0)
				else
					sep2:Hide()
					floorPill:Hide()
					myZoneBtn:SetPoint("LEFT", zonePill, "RIGHT", 8, 0)
				end
			end

			contPill:SetScript("OnClick", function(self)
				OpenDropList(self, continentItems, curContIdx, function(_, item)
					if item and item.continent then
						SetMapZoom(item.continent, 0)
					end
				end)
			end)

			zonePill:SetScript("OnClick", function(self)
				if not curZoneList then return end
				OpenDropList(self, curZoneList, curZoneIdx, function(_, item)
					if item then
						SetMapZoom(item.continent, item.zoneindex)
					end
				end)
			end)

			floorPill:SetScript("OnClick", function(self)
				if #curFloorItems == 0 then return end
				OpenDropList(self, curFloorItems, curFloorIdx, function(_, item)
					if item and item.level and SetDungeonMapLevel then
						SetDungeonMapLevel(item.level)
						SyncNavBreadcrumbs()
					end
				end)
			end)

			local navEventFrame = CreateFrame("FRAME")
			navEventFrame:RegisterEvent("WORLD_MAP_UPDATE")
			navEventFrame:SetScript("OnEvent", SyncNavBreadcrumbs)
			WorldMapFrame:HookScript("OnShow", SyncNavBreadcrumbs)
			WorldMapFrame:HookScript("OnHide", CloseDropList)
			if WorldMapLevelDropDown_Update then
				hooksecurefunc("WorldMapLevelDropDown_Update", SyncNavBreadcrumbs)
			end
			SyncNavBreadcrumbs()
		end

		----------------------------------------------------------------------
		-- Auto change zones
		----------------------------------------------------------------------

		if LeaMapsLC["AutoChangeZones"] == "On" then

			local prevZoneText = GetRealZoneText()

			-- Follow the player only if the map was showing the zone they just left
			local zoneEvent = CreateFrame("FRAME")
			zoneEvent:RegisterEvent("ZONE_CHANGED_NEW_AREA")
			zoneEvent:SetScript("OnEvent", function()
				if IsInInstance() then
					SetMapToCurrentZone()
					prevZoneText = GetRealZoneText()
					return
				end
				local cont, zone = GetCurrentMapContinent(), GetCurrentMapZone()
				if zone > 0 and select(zone, GetMapZones(cont)) == prevZoneText then
					SetMapToCurrentZone()
				end
				prevZoneText = GetRealZoneText()
			end)

		end

		-- Keep the World Map locked onto the active dungeon/instance map when opened inside an instance
		WorldMapFrame:HookScript("OnShow", function()
			if IsInInstance() then
				SetMapToCurrentZone()
			end
		end)

		----------------------------------------------------------------------
		-- Unlock map frame
		----------------------------------------------------------------------

		-- Create configuration panel
		local UnlockMapPanel = LeaMapsLC:CreatePanel("Unlock map frame", "UnlockMapPanel")

		-- Add controls
		LeaMapsLC:MakeTx(UnlockMapPanel, "Settings", 16, -72)
		LeaMapsLC:MakeSL(UnlockMapPanel, "MapScale", "Map Scale", "Drag to set the world map scale.|n|nYou can also rescale the world map by dragging the bottom-right corner.", 0.2, 3, 0.001, 16, -112, "%.1f")

		-- Back to Main Menu button
		UnlockMapPanel.b:HookScript("OnClick", function()
			UnlockMapPanel:Hide()
			LeaMapsLC["PageF"]:Show()
		end)

		-- Reset button
		UnlockMapPanel.r:HookScript("OnClick", function()
			LeaMapsCB["resetMapPosBtn"]:Click()
			UnlockMapPanel:Hide(); UnlockMapPanel:Show()
		end)

		-- Show panel when config button is clicked
		LeaMapsCB["UnlockMapFrameBtn"]:HookScript("OnClick", function()
			UnlockMapPanel:Show()
			LeaMapsLC["PageF"]:Hide()
		end)

		----------------------------------------------------------------------
		-- Show zone levels (WDM-style: appended to WorldMapFrameAreaLabel)
		----------------------------------------------------------------------

		do
			-- Zone name -> {minLevel, maxLevel[, minFish]}
			local zoneData = {
				-- Cities / no-level zones (minLevel=0 → always gray)
				["Moonglade"]                = {0,  0},
				["Ironforge"]                = {0,  80},
				["Silvermoon City"]          = {0,  80},
				["Stormwind City"]           = {0,  80},
				["Undercity"]                = {0,  80},
				["Darnassus"]                = {0,  80},
				["Orgrimmar"]                = {0,  80},
				["The Exodar"]               = {0,  80},
				["Thunder Bluff"]            = {0,  80},
				["Shattrath City"]           = {0,  80},
				["Dalaran"]                  = {0,  80},
				-- Eastern Kingdoms
				["Dun Morogh"]               = {1,  10,  "1"},
				["Elwynn Forest"]            = {1,  10,  "1"},
				["Eversong Woods"]           = {1,  10},
				["Tirisfal Glades"]          = {1,  10,  "1"},
				["Ghostlands"]               = {10, 20,  "1"},
				["Loch Modan"]               = {10, 20,  "1"},
				["Silverpine Forest"]        = {10, 20,  "1"},
				["Westfall"]                 = {10, 20,  "1"},
				["Redridge Mountains"]       = {15, 25,  "55"},
				["Hillsbrad Foothills"]      = {20, 30,  "55"},
				["Wetlands"]                 = {20, 30,  "55"},
				["Alterac Mountains"]        = {30, 40,  "130"},
				["Arathi Highlands"]         = {30, 40,  "130"},
				["Stranglethorn Vale"]       = {30, 45,  "130 (205)"},
				["Badlands"]                 = {35, 45},
				["Swamp of Sorrows"]         = {35, 45,  "130"},
				["Searing Gorge"]            = {43, 50},
				["The Hinterlands"]          = {45, 50},
				["Blasted Lands"]            = {45, 55},
				["Burning Steppes"]          = {50, 58,  "330"},
				["Western Plaguelands"]      = {51, 58,  "330"},
				["Blackrock Mountain"]       = {52, 60},
				["Eastern Plaguelands"]      = {53, 60,  "330"},
				["Deadwind Pass"]            = {55, 60,  "330"},
				["Isle of Quel'Danas"]       = {70, 70},
				["Plaguelands: The Scarlet Enclave"] = {55, 58},
				-- Kalimdor
				["Azuremyst Isle"]           = {1,  10,  "1"},
				["Durotar"]                  = {1,  10,  "1"},
				["Mulgore"]                  = {1,  10,  "1"},
				["Teldrassil"]               = {1,  10,  "1"},
				["Bloodmyst Isle"]           = {10, 20,  "1"},
				["Darkshore"]                = {10, 20,  "1"},
				["The Barrens"]              = {10, 25,  "1"},
				["Stonetalon Mountains"]     = {15, 27,  "55"},
				["Ashenvale"]                = {18, 30,  "55"},
				["Duskwood"]                 = {18, 30,  "55"},
				["Thousand Needles"]         = {25, 35,  "130"},
				["Desolace"]                 = {30, 40,  "130"},
				["Dustwallow Marsh"]         = {35, 45,  "130"},
				["Feralas"]                  = {40, 50,  "205 (330)"},
				["Tanaris"]                  = {40, 50,  "205"},
				["Azshara"]                  = {48, 55,  "205 (330)"},
				["Felwood"]                  = {48, 55,  "205"},
				["Un'Goro Crater"]           = {48, 55,  "205"},
				["Silithus"]                 = {55, 60,  "330"},
				["Winterspring"]             = {53, 60,  "330"},
				-- Outland
				["Hellfire Peninsula"]       = {58, 63,  "305 (355)"},
				["Zangarmarsh"]              = {60, 64},
				["Terokkar Forest"]          = {62, 65,  "355 (405)"},
				["Nagrand"]                  = {64, 67,  "280"},
				["Blade's Edge Mountains"]   = {65, 68},
				["Netherstorm"]              = {67, 70},
				["Shadowmoon Valley"]        = {67, 70,  "280"},
				-- Northrend
				["Borean Tundra"]            = {68, 72,  "380 (475)"},
				["Howling Fjord"]            = {68, 72,  "380 (475)"},
				["Dragonblight"]             = {71, 74,  "380 (475)"},
				["Grizzly Hills"]            = {73, 75,  "380 (475)"},
				["Zul'Drak"]                 = {74, 77},
				["Crystalsong Forest"]       = {74, 76},
				["Sholazar Basin"]           = {76, 78,  "430 (525)"},
				["Hrothgar's Landing"]       = {77, 80},
				["Icecrown"]                 = {77, 80},
				["The Storm Peaks"]          = {77, 80},
				["Wintergrasp"]              = {77, 80,  "430 (525)"},
			}
			LeaMapsLC.ZoneData = zoneData

			-- WDM-style color selection based on player vs zone levels
			local function GetLevelColor(minLvl, maxLvl)
				if minLvl <= 0 then return GRAY_FONT_COLOR_CODE end
				local pLevel = UnitLevel("player")
				local lvh = (pLevel < 60) and (minLvl - 2) or (minLvl - 1)
				if pLevel < lvh then
					return RED_FONT_COLOR_CODE
				elseif pLevel > maxLvl + 3 then
					return GRAY_FONT_COLOR_CODE
				elseif pLevel >= maxLvl and pLevel <= maxLvl + 3 then
					return GREEN_FONT_COLOR_CODE
				elseif pLevel > minLvl and pLevel < maxLvl then
					return YELLOW_FONT_COLOR_CODE
				else
					return ORANGE_FONT_COLOR_CODE
				end
			end

			-- Append zone levels (and fishing) to WorldMapFrameAreaLabel, like WDM
			local lastAreaRaw, lastAreaFormatted, lastAreaShowFish, lastAreaPlayerLvl
			WorldMapButton:HookScript("OnUpdate", function()
				if LeaMapsLC["ShowZoneLevels"] ~= "On" then return end
				local text = WorldMapFrameAreaLabel:GetText()
				if not text or text == "" or text == lastAreaFormatted then return end

				local showFish = (LeaMapsLC["ShowFishingLevels"] == "On")
				local pLvl = UnitLevel("player")
				if text == lastAreaRaw and showFish == lastAreaShowFish and pLvl == lastAreaPlayerLvl and lastAreaFormatted then
					WorldMapFrameAreaLabel:SetText(lastAreaFormatted)
					return
				end

				local data = zoneData[localToEnglish[text] or text]
				if not data then return end

				local minLvl, maxLvl = data[1], data[2]
				local color = GetLevelColor(minLvl, maxLvl)
				local newText
				if minLvl == maxLvl then
					newText = text .. " " .. color .. "(" .. maxLvl .. ")" .. FONT_COLOR_CODE_CLOSE
				else
					newText = text .. " " .. color .. "(" .. minLvl .. "-" .. maxLvl .. ")" .. FONT_COLOR_CODE_CLOSE
				end

				if showFish and data[3] then
					newText = newText .. "  " .. L["Fishing"] .. ": " .. data[3]
				end

				lastAreaRaw = text
				lastAreaShowFish = showFish
				lastAreaPlayerLvl = pLvl
				lastAreaFormatted = newText
				WorldMapFrameAreaLabel:SetText(newText)
			end)

			-- Reset the label so the fishing toggle applies immediately
			local function ForceAreaLabelReset()
				if WorldMapFrame:IsShown() then
					WorldMapFrame_Update()
				end
			end

			-- Update when options change
			LeaMapsCB["ShowZoneLevels"]:HookScript("OnClick", ForceAreaLabelReset)

			-- Create configuration panel
			local levelFrame = LeaMapsLC:CreatePanel("Show zone levels", "levelFrame")
			LeaMapsLC:MakeTx(levelFrame, "Settings", 16, -72)
			LeaMapsLC:MakeCB(levelFrame, "ShowFishingLevels", "Show minimum fishing skill levels", 16, -92, false, "If checked, the minimum fishing skill levels will be shown.")

			LeaMapsCB["ShowFishingLevels"]:HookScript("OnClick", ForceAreaLabelReset)

			levelFrame.b:HookScript("OnClick", function()
				levelFrame:Hide()
				LeaMapsLC["PageF"]:Show()
			end)
			levelFrame.r:HookScript("OnClick", function()
				LeaMapsLC["ShowFishingLevels"] = "On"
				levelFrame:Hide(); levelFrame:Show()
			end)
			LeaMapsCB["ShowZoneLevelsBtn"]:HookScript("OnClick", function()
				if IsShiftKeyDown() and IsControlKeyDown() then
					LeaMapsLC["ShowFishingLevels"] = "On"
					if levelFrame:IsShown() then levelFrame:Hide(); levelFrame:Show() end
				else
					levelFrame:Show()
					LeaMapsLC["PageF"]:Hide()
				end
			end)
		end

		----------------------------------------------------------------------
		-- Obsidian Bottom Bar Coordinates Readout (Cursor | Player)
		----------------------------------------------------------------------

		do
			local coordWrap = CreateFrame("Frame", "PathfinderMapCoords", mapBottomBar)
			coordWrap:SetSize(336, 22)
			coordWrap:SetPoint("CENTER", mapBottomBar, "CENTER", 0, 0)
			coordWrap:SetFrameStrata("FULLSCREEN_DIALOG")
			coordWrap:SetFrameLevel(mapBottomBar:GetFrameLevel() + 4)

			local curLbl = coordWrap:CreateFontString(nil, "OVERLAY")
			SetObsMapFont(curLbl, 10.5)
			curLbl:SetPoint("LEFT", coordWrap, "LEFT", 6, 0)
			curLbl:SetTextColor(0.46, 0.51, 0.60)
			curLbl:SetText("CURSOR")

			local curVal = coordWrap:CreateFontString(nil, "OVERLAY")
			SetObsMapFont(curVal, 12.5)
			curVal:SetPoint("LEFT", curLbl, "RIGHT", 6, 0)
			curVal:SetWidth(94)
			curVal:SetJustifyH("LEFT")
			curVal:SetTextColor(0.92, 0.95, 0.99)
			curVal:SetText("--.-, --.-")

			local div = coordWrap:CreateTexture(nil, "ARTWORK")
			div:SetSize(1, 13)
			div:SetPoint("CENTER", coordWrap, "CENTER", 0, 0)
			div:SetTexture(OBS_WHITE)
			div:SetVertexColor(1, 1, 1, 0.14)

			local plrLbl = coordWrap:CreateFontString(nil, "OVERLAY")
			SetObsMapFont(plrLbl, 10.5)
			plrLbl:SetPoint("LEFT", div, "RIGHT", 14, 0)
			plrLbl:SetTextColor(0.46, 0.51, 0.60)
			plrLbl:SetText("PLAYER")

			local plrVal = coordWrap:CreateFontString(nil, "OVERLAY")
			SetObsMapFont(plrVal, 12.5)
			plrVal:SetPoint("LEFT", plrLbl, "RIGHT", 6, 0)
			plrVal:SetWidth(94)
			plrVal:SetJustifyH("LEFT")
			plrVal:SetTextColor(0.48, 0.93, 0.66)
			plrVal:SetText("--.-, --.-")

			local cPlayerTime = -1

			-- Get cursor position normalized over WorldMapDetailFrame (0-1)
			local function GetMapCursorPosition()
				local scale = WorldMapDetailFrame:GetEffectiveScale()
				local cx, cy = GetCursorPosition()
				local width, height = WorldMapDetailFrame:GetSize()
				if not width or width == 0 or height == 0 then return nil, nil end
				local centerX, centerY = WorldMapDetailFrame:GetCenter()
				if not centerX then return nil, nil end
				local rx = (cx / scale - (centerX - width * 0.5)) / width
				local ry = (centerY + height * 0.5 - cy / scale) / height
				return rx, ry
			end

			local lastCursorRx, lastCursorRy, lastPx, lastPy

			coordWrap:SetScript("OnUpdate", function(self, elapsed)
				if cPlayerTime > 0.08 or cPlayerTime == -1 then
					if MouseIsOver(WorldMapDetailFrame) then
						local rx, ry = GetMapCursorPosition()
						if rx and ry and rx >= 0 and rx <= 1 and ry >= 0 and ry <= 1 then
							local cx = floor(rx * 1000 + 0.5) / 10
							local cy = floor(ry * 1000 + 0.5) / 10
							if cx ~= lastCursorRx or cy ~= lastCursorRy then
								lastCursorRx, lastCursorRy = cx, cy
								curVal:SetFormattedText("%.1f, %.1f", cx, cy)
							end
						else
							if lastCursorRx then
								lastCursorRx, lastCursorRy = nil, nil
								curVal:SetText("--.-, --.-")
							end
						end
					else
						if lastCursorRx then
							lastCursorRx, lastCursorRy = nil, nil
							curVal:SetText("--.-, --.-")
						end
					end
				end
				if cPlayerTime > 0.2 or cPlayerTime == -1 then
					local px, py = GetPlayerMapPosition("player")
					if px and py and (px ~= 0 or py ~= 0) then
						local nx = floor(px * 1000 + 0.5) / 10
						local ny = floor(py * 1000 + 0.5) / 10
						if nx ~= lastPx or ny ~= lastPy then
							lastPx, lastPy = nx, ny
							plrVal:SetFormattedText("%.1f, %.1f", nx, ny)
						end
					else
						if lastPx then
							lastPx, lastPy = nil, nil
							plrVal:SetText("--.-, --.-")
						end
					end
					cPlayerTime = 0
				end
				cPlayerTime = cPlayerTime + elapsed
			end)

			local function SetupCoords()
				if LeaMapsLC["ShowCoords"] == "On" then
					coordWrap:Show()
				else
					coordWrap:Hide()
				end
			end

			LeaMapsCB["ShowCoords"]:HookScript("OnClick", SetupCoords)
			SetupCoords()
		end

		----------------------------------------------------------------------
		-- Map position (movable/unlockable world map frame)
		----------------------------------------------------------------------

		-- Remove the map from the UI panel system so other panels never move it
		if customMap then
		local pendingDetachCustom = false
		local detachCustomRegenFrame
		local function DetachMapFromUIPanels()
			if InCombatLockdown() then
				pendingDetachCustom = true
				if not detachCustomRegenFrame then
					detachCustomRegenFrame = CreateFrame("Frame")
					detachCustomRegenFrame:SetScript("OnEvent", function(self)
						self:UnregisterEvent("PLAYER_REGEN_ENABLED")
						if pendingDetachCustom then
							pendingDetachCustom = false
							DetachMapFromUIPanels()
						end
					end)
				end
				detachCustomRegenFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
				return
			end
			WorldMapFrame:SetAttribute("UIPanelLayout-defined", true)
			WorldMapFrame:SetAttribute("UIPanelLayout-area", nil)
			WorldMapFrame:SetAttribute("UIPanelLayout-pushable", nil)
			WorldMapFrame:SetAttribute("UIPanelLayout-allowOtherPanels", true)
			WorldMapFrame:SetAttribute("UIPanelLayout-whileDead", true)
			-- Keep the map above standard panels (character frame is MEDIUM)
			WorldMapFrame:SetFrameStrata("HIGH")
			-- SetFrameStrata cascades to children, so restore the tooltips or they render behind the map
			for _, tip in ipairs({WorldMapTooltip, WorldMapCompareTooltip1, WorldMapCompareTooltip2}) do
				tip:SetFrameStrata("TOOLTIP")
			end
		end
		if not InCombatLockdown() then
			UIPanelWindows["WorldMapFrame"] = nil
		end
		DetachMapFromUIPanels()

		-- Blizzard re-registers the panel in WorldMap_ToggleSizeDown, so detach again
		hooksecurefunc("WorldMap_ToggleSizeDown", DetachMapFromUIPanels)

		-- Enable movement (mirrors Mapster approach)
		WorldMapFrame:SetMovable(true)
		WorldMapFrame:SetToplevel(true)
		WorldMapFrame:SetClampedToScreen(false)
		WorldMapFrame:RegisterForDrag("LeftButton")
		WorldMapFrame:SetScript("OnDragStart", function()
			if LeaMapsLC["UnlockMapFrame"] == "On" and
			   WORLDMAP_SETTINGS and WORLDMAP_SETTINGS.size == WORLDMAP_WINDOWED_SIZE then
				WorldMapFrame:StartMoving()
			end
		end)
		WorldMapFrame:SetScript("OnDragStop", function()
			WorldMapFrame:StopMovingOrSizing()
			WorldMapFrame:SetUserPlaced(false)
			LeaMapsLC["MapPosA"], void, LeaMapsLC["MapPosR"], LeaMapsLC["MapPosX"], LeaMapsLC["MapPosY"] = WorldMapFrame:GetPoint()
			if WorldMapTitleButton_OnDragStop then WorldMapTitleButton_OnDragStop() end
		end)

		-- Force windowed map mode
		if not GetCVarBool("miniWorldMap") then
			SetCVar("miniWorldMap", "1")
		end

		-- The CVar only applies via ToggleWorldMap, so enforce windowed mode on every show
		if WORLDMAP_SETTINGS and WORLDMAP_SETTINGS.size ~= WORLDMAP_WINDOWED_SIZE then
			WorldMap_ToggleSizeDown()
		end
		WorldMapFrame:HookScript("OnShow", function()
			if WORLDMAP_SETTINGS and WORLDMAP_SETTINGS.size ~= WORLDMAP_WINDOWED_SIZE then
				WorldMap_ToggleSizeDown()
			end
		end)

		-- Fit the clickable area to the visible map (plus a drag border when unlocked)
		local function SetMapHitRect()
			local fl, fr, ft, fb = WorldMapFrame:GetLeft(), WorldMapFrame:GetRight(), WorldMapFrame:GetTop(), WorldMapFrame:GetBottom()
			local sl, sr, st, sb = WorldMapScrollFrame:GetLeft(), WorldMapScrollFrame:GetRight(), WorldMapScrollFrame:GetTop(), WorldMapScrollFrame:GetBottom()
			if not fl or not sl then return end
			local k = WorldMapScrollFrame:GetEffectiveScale() / WorldMapFrame:GetEffectiveScale()
			local m, mt, mb = 0, 36, 32
			if LeaMapsLC["UnlockMapFrame"] == "On" then m, mt, mb = 18, 42, 36 end
			WorldMapFrame:SetHitRectInsets((sl - m) * k - fl, fr - (sr + m) * k, ft - (st + mt) * k, (sb - mb) * k - fb)
		end
		LeaMapsCB["UnlockMapFrame"]:HookScript("OnClick", SetMapHitRect)

		-- Restore saved scale and position every time the map is shown
		WorldMapFrame:HookScript("OnShow", function()
			LeaMapsLC:ApplyMapScale()
			WorldMapFrame:ClearAllPoints()
			WorldMapFrame:SetPoint(LeaMapsLC["MapPosA"], UIParent, LeaMapsLC["MapPosR"], LeaMapsLC["MapPosX"], LeaMapsLC["MapPosY"])
			if WorldMapTitleButton_OnDragStop then WorldMapTitleButton_OnDragStop() end
			SetMapHitRect()
		end)
		end

		-- ElvUI: restore EnableMouse (ElvUI noops it) and hide its backdrop
		if LeaMapsLC.ElvUI then
			if rawget(WorldMapFrame, "EnableMouse") then
				WorldMapFrame.EnableMouse = nil
			end
			hooksecurefunc(WorldMapFrame, "Show", function()
				if not WorldMapFrame:IsMouseEnabled() then
					WorldMapFrame:EnableMouse(true)
				end
			end)
			if customMap then WorldMapFrame:HookScript("OnShow", function()
				if WorldMapFrame.backdrop then WorldMapFrame.backdrop:Hide() end
				if WorldMapDetailFrame and WorldMapDetailFrame.backdrop then
					WorldMapDetailFrame.backdrop:Hide()
				end
			end) end
		end

		-- Carbonite fix
		if customMap and LeaMapsLC.Carbonite then
			hooksecurefunc(WorldMapFrame, "Show", function()
				if Nx and Nx.db and Nx.db.profile and Nx.db.profile.Map and Nx.db.profile.Map.MaxOverride == false then
					WorldMapFrame:ClearAllPoints()
					WorldMapFrame:SetPoint(LeaMapsLC["MapPosA"], UIParent, LeaMapsLC["MapPosR"], LeaMapsLC["MapPosX"], LeaMapsLC["MapPosY"])
					if WorldMapTitleButton_OnDragStop then WorldMapTitleButton_OnDragStop() end
				end
			end)
		end

		----------------------------------------------------------------------
		-- Set map opacity
		----------------------------------------------------------------------

		if not customMap then
			LeaLockList["SetMapOpacity"] = true
			LeaMapsLC:LockItem(LeaMapsCB["SetMapOpacity"], true)
			LeaMapsLC:LockItem(LeaMapsCB["UnlockMapFrame"], true)
		end

		-- ElvUI: lock SetMapOpacity if ElvUI's worldmap module is active (they conflict)
		if LeaMapsLC.ElvUI then
			local E = LeaMapsLC.ElvUI
			if E.private and E.private.worldmap and E.private.worldmap.enable then
			LeaLockList["SetMapOpacity"] = true
			end
		end

		if LeaMapsLC["SetMapOpacity"] == "On" and not LeaLockList["SetMapOpacity"] then

			local alphaFrame = LeaMapsLC:CreatePanel("Set map opacity", "alphaFrame")

			LeaMapsLC:MakeTx(alphaFrame, "Settings", 16, -72)
			LeaMapsLC:MakeWD(alphaFrame, "Set map opacity while stationary and while moving.", 16, -92)
			LeaMapsLC:MakeSL(alphaFrame, "stationaryOpacity", "Stationary", "Drag to set the map opacity for when your character is stationary.", 0.1, 1, 0.1, 36, -142, "%.1f")
			LeaMapsLC:MakeSL(alphaFrame, "movingOpacity", "Moving", "Drag to set the map opacity for when your character is moving.", 0.1, 1, 0.1, 206, -142, "%.1f")
			LeaMapsLC:MakeCB(alphaFrame, "NoFadeCursor", "Use stationary opacity while pointing at map", 16, -182, false, "If checked, pointing at the map while your character is moving will cause the stationary opacity setting to be applied.")

			-- 3.3.5a has no PlayerMovementFrameFader; parent to WorldMapFrame so 0 ticks run while map is closed
			local moving
			local function UpdateFade()
				if not WorldMapFrame:IsShown() then moving = nil return end
				local nowMoving = GetUnitSpeed("player") ~= 0 and not (LeaMapsLC["NoFadeCursor"] == "On" and WorldMapFrame:IsMouseOver())
				if nowMoving == moving then return end
				moving = nowMoving
				local alpha = nowMoving and LeaMapsLC["movingOpacity"] or LeaMapsLC["stationaryOpacity"]
				UIFrameFadeIn(WorldMapFrame, 0.5, WorldMapFrame:GetAlpha(), alpha)
				if WorldMapBlobFrame then
					WorldMapBlobFrame:SetFillAlpha(128 * alpha)
					WorldMapBlobFrame:SetBorderAlpha(192 * alpha)
				end
			end
			local fadeDriver = CreateFrame("Frame", nil, WorldMapFrame)
			local fadeElapsed = 0
			fadeDriver:SetScript("OnUpdate", function(_, elapsed)
				fadeElapsed = fadeElapsed + elapsed
				if fadeElapsed >= 0.2 then
					fadeElapsed = 0
					UpdateFade()
				end
			end)
			fadeDriver:SetScript("OnHide", function()
				moving = nil
				fadeElapsed = 0
			end)

			local function SetMapOpacity()
				LeaMapsCB["stationaryOpacity"].f:SetFormattedText("%.0f%%", LeaMapsLC["stationaryOpacity"] * 100)
				LeaMapsCB["movingOpacity"].f:SetFormattedText("%.0f%%", LeaMapsLC["movingOpacity"] * 100)
				moving = nil
				UpdateFade()
			end

			LeaMapsCB["stationaryOpacity"]:HookScript("OnValueChanged", SetMapOpacity)
			LeaMapsCB["movingOpacity"]:HookScript("OnValueChanged", SetMapOpacity)
			WorldMapFrame:HookScript("OnShow", SetMapOpacity)
			SetMapOpacity()

			alphaFrame.b:HookScript("OnClick", function()
				alphaFrame:Hide()
				LeaMapsLC["PageF"]:Show()
			end)

			alphaFrame.r:HookScript("OnClick", function()
				LeaMapsLC["stationaryOpacity"] = 1.0
				LeaMapsLC["movingOpacity"] = 0.5
				LeaMapsLC["NoFadeCursor"] = "On"
				SetMapOpacity()
				alphaFrame:Hide(); alphaFrame:Show()
			end)

			LeaMapsCB["SetMapOpacityBtn"]:HookScript("OnClick", function()
				if IsShiftKeyDown() and IsControlKeyDown() then
					LeaMapsLC["stationaryOpacity"] = 1.0
					LeaMapsLC["movingOpacity"] = 0.5
					LeaMapsLC["NoFadeCursor"] = "On"
					SetMapOpacity()
					if alphaFrame:IsShown() then alphaFrame:Hide(); alphaFrame:Show(); end
				else
					alphaFrame:Show()
					LeaMapsLC["PageF"]:Hide()
				end
			end)

		end

		----------------------------------------------------------------------
		-- Hide town and city icons
		----------------------------------------------------------------------

		if LeaMapsLC["HideTownCityIcons"] == "On" then
			hooksecurefunc("WorldMapFrame_Update", function()
				if GetCurrentMapZone() == 0 then
					for i = 1, GetNumMapLandmarks() do
						local void, void, textureIndex = GetMapLandmarkInfo(i)
						-- 5 is a town, 6 is a city
						if (textureIndex == 5 or textureIndex == 6) and _G["WorldMapFramePOI" .. i] then
							_G["WorldMapFramePOI" .. i]:Hide()
						end
					end
				end
			end)
		end

		----------------------------------------------------------------------
		-- Enlarge player arrow
		----------------------------------------------------------------------

		if LeaMapsLC["EnlargePlayerArrow"] == "On" then

			local arrowFrame = LeaMapsLC:CreatePanel("Enlarge player arrow", "arrowFrame")

			LeaMapsLC:MakeTx(arrowFrame, "Settings", 16, -72)
			LeaMapsLC:MakeWD(arrowFrame, "Set the player arrow size.", 16, -92)
			LeaMapsLC:MakeSL(arrowFrame, "PlayerArrowSize", "Player Arrow", "Drag to set the player arrow size.", 16, 64, 1, 36, -142, "%.0f")

			local function SetArrowSize()
				LeaMapsCB["PlayerArrowSize"].f:SetText(LeaMapsLC["PlayerArrowSize"] .. " (" .. string.format("%.0f%%", LeaMapsLC["PlayerArrowSize"] / 16 * 100) .. ")")
				LeaMapsZoom.PLAYER_ARROW_SIZE = LeaMapsLC["PlayerArrowSize"]
			end

			LeaMapsCB["PlayerArrowSize"]:HookScript("OnValueChanged", SetArrowSize)
			SetArrowSize()

			arrowFrame.b:HookScript("OnClick", function()
				arrowFrame:Hide()
				LeaMapsLC["PageF"]:Show()
			end)

			arrowFrame.r:HookScript("OnClick", function()
				LeaMapsLC["PlayerArrowSize"] = 27
				SetArrowSize()
				arrowFrame:Hide(); arrowFrame:Show()
			end)

			LeaMapsCB["EnlargePlayerArrowBtn"]:HookScript("OnClick", function()
				if IsShiftKeyDown() and IsControlKeyDown() then
					LeaMapsLC["PlayerArrowSize"] = 27
					SetArrowSize()
					if arrowFrame:IsShown() then arrowFrame:Hide(); arrowFrame:Show(); end
				else
					arrowFrame:Show()
					LeaMapsLC["PageF"]:Hide()
				end
			end)

		end

		----------------------------------------------------------------------
		-- Class colored icons
		----------------------------------------------------------------------

		MagnifyOptions.enableOldPartyIcons = LeaMapsLC["UseClassIcons"] == "Off"

		if LeaMapsLC["UseClassIcons"] == "On" then

			local classFrame = LeaMapsLC:CreatePanel("Class colored icons", "classFrame")

			LeaMapsLC:MakeTx(classFrame, "Settings", 16, -72)
			LeaMapsLC:MakeWD(classFrame, "Set the group icon size.", 16, -92)
			LeaMapsLC:MakeSL(classFrame, "ClassIconSize", "Group Icons", "Drag to set the group icon size.", 8, 40, 1, 36, -142, "%.0f")

			local prevIcon = classFrame:CreateTexture(nil, "ARTWORK")
			prevIcon:SetPoint("CENTER", classFrame, "TOPLEFT", 240, -152)
			prevIcon:SetTexture("Interface\\AddOns\\" .. ADDON_NAME .. "\\Leatrix_Maps\\Leatrix_Maps_Icon")
			prevIcon:SetSize(12, 12)
			prevIcon:SetVertexColor(0.78, 0.61, 0.43, 1)

			local function SetIconSize()
				LeaMapsCB["ClassIconSize"].f:SetText(LeaMapsLC["ClassIconSize"] .. " (" .. string.format("%.0f%%", LeaMapsLC["ClassIconSize"] / 12 * 100) .. ")")
				LeaMapsZoom.SetGroupIconSize(LeaMapsLC["ClassIconSize"])
				prevIcon:SetSize(LeaMapsLC["ClassIconSize"], LeaMapsLC["ClassIconSize"])
			end

			LeaMapsCB["ClassIconSize"]:HookScript("OnValueChanged", SetIconSize)
			SetIconSize()

			classFrame.b:HookScript("OnClick", function()
				classFrame:Hide()
				LeaMapsLC["PageF"]:Show()
			end)

			classFrame.r:HookScript("OnClick", function()
				LeaMapsLC["ClassIconSize"] = 12
				SetIconSize()
				classFrame:Hide(); classFrame:Show()
			end)

			LeaMapsCB["UseClassIconsBtn"]:HookScript("OnClick", function()
				if IsShiftKeyDown() and IsControlKeyDown() then
					LeaMapsLC["ClassIconSize"] = 12
					SetIconSize()
					if classFrame:IsShown() then classFrame:Hide(); classFrame:Show(); end
				else
					classFrame:Show()
					LeaMapsLC["PageF"]:Hide()
				end
			end)

		end

		----------------------------------------------------------------------
		-- Remember zoom level and increase zoom level
		----------------------------------------------------------------------

		do

			local IncreaseZoomFrame = LeaMapsLC:CreatePanel("Increase zoom level", "IncreaseZoomFrame")

			LeaMapsLC:MakeTx(IncreaseZoomFrame, "Settings", 16, -72)
			LeaMapsLC:MakeWD(IncreaseZoomFrame, "Set the maximum zoom scale.", 16, -92)
			LeaMapsLC:MakeSL(IncreaseZoomFrame, "IncreaseZoomMax", "Maximum", "Drag to set the maximum zoom level.|n|nOpen the map to see the maximum zoom level change as you drag the slider.", 1, 6, 0.1, 36, -142, "%.1f")
			-- 3.3.5a only: zoom speed
			LeaMapsLC:MakeSL(IncreaseZoomFrame, "ZoomStep", "Zoom speed", "Drag to set how far each mouse wheel step zooms.", LeaMapsZoom.ZOOMSTEP_SLIDER_MIN, LeaMapsZoom.ZOOMSTEP_SLIDER_MAX, LeaMapsZoom.ZOOMSTEP_SLIDER_STEP, 206, -142, "%.2f")

			local function SetZoomFunc()
				LeaMapsCB["IncreaseZoomMax"].f:SetFormattedText("%.0f%%", LeaMapsLC["IncreaseZoomMax"] * 100)
				LeaMapsCB["ZoomStep"].f:SetFormattedText("%.2f", LeaMapsLC["ZoomStep"])
				MagnifyOptions.enablePersistZoom = LeaMapsLC["RememberZoom"] == "On"
				MagnifyOptions.maxZoom = LeaMapsZoom.MAXZOOM_DEFAULT * (LeaMapsLC["IncreaseZoom"] == "On" and LeaMapsLC["IncreaseZoomMax"] or 1)
				MagnifyOptions.zoomStep = LeaMapsLC["ZoomStep"]
			end

			LeaMapsCB["IncreaseZoomMax"]:HookScript("OnValueChanged", SetZoomFunc)
			LeaMapsCB["ZoomStep"]:HookScript("OnValueChanged", SetZoomFunc)
			LeaMapsCB["IncreaseZoom"]:HookScript("OnClick", SetZoomFunc)
			LeaMapsCB["RememberZoom"]:HookScript("OnClick", SetZoomFunc)
			SetZoomFunc()

			IncreaseZoomFrame.b:HookScript("OnClick", function()
				IncreaseZoomFrame:Hide()
				LeaMapsLC["PageF"]:Show()
			end)

			IncreaseZoomFrame.r:HookScript("OnClick", function()
				LeaMapsLC["IncreaseZoomMax"] = 2
				LeaMapsLC["ZoomStep"] = LeaMapsZoom.ZOOMSTEP_DEFAULT
				SetZoomFunc()
				IncreaseZoomFrame:Hide(); IncreaseZoomFrame:Show()
			end)

			LeaMapsCB["IncreaseZoomBtn"]:HookScript("OnClick", function()
				if IsShiftKeyDown() and IsControlKeyDown() then
					LeaMapsLC["IncreaseZoomMax"] = 2
					SetZoomFunc()
					if IncreaseZoomFrame:IsShown() then IncreaseZoomFrame:Hide(); IncreaseZoomFrame:Show(); end
				else
					IncreaseZoomFrame:Show()
					LeaMapsLC["PageF"]:Hide()
				end
			end)

		end

		----------------------------------------------------------------------
		-- Center map on player (no reload required)
		----------------------------------------------------------------------

		do

			local cTime = -1

			-- Scroll units are unscaled detail frame pixels
			local function cUpdate(self, elapsed)
				if cTime > 2 or cTime == -1 then
					if WorldMapScrollFrame.panning then return end
					if IsShiftKeyDown() then cTime = -2000 return end
					local x, y = GetPlayerMapPosition("player")
					if x ~= 0 or y ~= 0 then
						local scale = WorldMapDetailFrame:GetScale()
						local w, h = WorldMapDetailFrame:GetWidth(), WorldMapDetailFrame:GetHeight()
						local viewW, viewH = WorldMapScrollFrame:GetWidth() / scale, WorldMapScrollFrame:GetHeight() / scale
						WorldMapScrollFrame:SetHorizontalScroll(min(max(0, x * w - viewW / 2), w - viewW))
						WorldMapScrollFrame:SetVerticalScroll(min(max(0, y * h - viewH / 2), h - viewH))
						LeaMapsZoom.AfterScrollOrPan()
						cTime = 0
					end
				end
				cTime = cTime + elapsed
			end

			local cFrame = CreateFrame("FRAME", nil, WorldMapFrame)

			local function SetUpdateFunc()
				cTime = -1
				if LeaMapsLC["CenterMapOnPlayer"] == "On" then
					cFrame:SetScript("OnUpdate", cUpdate)
				else
					cFrame:SetScript("OnUpdate", nil)
				end
			end

			LeaMapsCB["CenterMapOnPlayer"]:HookScript("OnClick", SetUpdateFunc)
			SetUpdateFunc()

			local function SetCenterNow()
				if LeaMapsLC["CenterMapOnPlayer"] == "On" then
					if IsShiftKeyDown() then cTime = -2000 else cTime = -1 end
				end
			end
			local function SetCenterSoon()
				if LeaMapsLC["CenterMapOnPlayer"] == "On" then
					if IsShiftKeyDown() then cTime = -2000 else cTime = 1.7 end
				end
			end

			WorldMapButton:HookScript("OnMouseUp", SetCenterSoon)
			WorldMapFrame:HookScript("OnShow", SetCenterNow)
			WorldMapScrollFrame:HookScript("OnMouseWheel", SetCenterSoon)

		end

		----------------------------------------------------------------------
		-- Show points of interest (manual textures on WorldMapDetailFrame)
		----------------------------------------------------------------------

		do
			local PinData = Leatrix_Maps["Icons"]

			-- Pool of pin frames for reuse
			local pinPool = {}

			local function AcquirePin()
				local pin = table.remove(pinPool)
				if not pin then
					pinCounter = pinCounter + 1
					local n = "LeaMapsAtlasPOI" .. pinCounter
					pin = CreateFrame("Button", n, WorldMapButton)
					pin:SetSize(32, 32)
					pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")
					pin.tex = pin:CreateTexture(n .. "Texture", "BACKGROUND")
					pin.tex:SetWidth(16)
					pin.tex:SetHeight(16)
					pin.tex:SetPoint("CENTER", 0, 0)
					pin.tex:SetTexture(wdmAtlasTex)
					pin.glow = pin:CreateTexture(n .. "GlowTexture", "OVERLAY")
					pin.glow:SetAllPoints(pin.tex)
					pin.glow:SetTexture(wdmAtlasTex)
					pin.glow:SetBlendMode("ADD")
					pin.glow:SetAlpha(0)
					pin.hi = pin:CreateTexture(n .. "HighlightTexture", "HIGHLIGHT")
					pin.hi:SetAllPoints(pin.tex)
					pin.hi:SetTexture(wdmAtlasTex)
					pin.hi:SetBlendMode("ADD")
					pin.hi:SetAlpha(0.4)
				end
				pin:Show()
				return pin
			end

			local function ReleasePin(pin)
				pin:Hide()
				pin:ClearAllPoints()
				pin:SetScript("OnEnter", nil)
				pin:SetScript("OnLeave", nil)
				pin:SetScript("OnMouseUp", nil)
				table.insert(pinPool, pin)
			end

			local function ReleaseAllPins()
				for i = #activePins, 1, -1 do
					ReleasePin(activePins[i])
					activePins[i] = nil
				end
			end

			local function PositionPin(pin)
				local zoom = WorldMapDetailFrame:GetScale()
				if not zoom or zoom <= 0 then zoom = 1 end
				pin:SetScale(1 / zoom)
				pin:ClearAllPoints()
				pin:SetPoint("CENTER", WorldMapDetailFrame, "TOPLEFT", pin.px * zoom, pin.py * zoom)
			end

			local function RescaleAllPins()
				for i = 1, #activePins do
					PositionPin(activePins[i])
				end
			end

			local function RefreshPOI()
				ReleaseAllPins()
				if LeaMapsLC["ShowPointsOfInterest"] ~= "On" then return end

				local mapID = GetCurrentMapID()
				if not mapID or not PinData[mapID] then return end

				local mapW = WorldMapDetailFrame:GetWidth()
				local mapH = WorldMapDetailFrame:GetHeight()
				if not mapW or mapW == 0 then return end

				local count = #PinData[mapID]
				for i = 1, count do
					local pinInfo = PinData[mapID][i]
					if not pinInfo then break end

					local pType = pinInfo[1]
					local show = false

					if LeaMapsLC["ShowDungeonIcons"] == "On" and (pType == "Dungeon" or pType == "Raid" or pType == "Dunraid") then
						show = true
					elseif LeaMapsLC["ShowTravelPoints"] == "On" and playerFaction == "Alliance" and (pType == "FlightA" or pType == "FlightN" or pType == "TravelA" or pType == "TravelN") then
						show = true
					elseif LeaMapsLC["ShowTravelPoints"] == "On" and playerFaction == "Horde" and (pType == "FlightH" or pType == "FlightN" or pType == "TravelH" or pType == "TravelN") then
						show = true
					elseif LeaMapsLC["ShowTravelOpposing"] == "On" and playerFaction == "Alliance" and (pType == "FlightH" or pType == "TravelH") then
						show = true
					elseif LeaMapsLC["ShowTravelOpposing"] == "On" and playerFaction == "Horde" and (pType == "FlightA" or pType == "TravelA") then
						show = true
					elseif LeaMapsLC["ShowSpiritHealers"] == "On" and pType == "Spirit" then
						show = true
					elseif LeaMapsLC["ShowZoneCrossings"] == "On" and pType == "Arrow" then
						show = true
					end

					if show then
						local pin = AcquirePin()

						-- Position (pinInfo[2] = x%, pinInfo[3] = y%)
						local px = (pinInfo[2] / 100) * mapW
						local py = -(pinInfo[3] / 100) * mapH
						-- Anchor CENTER since the pin is resized from atlas data
						pin.px, pin.py = px, py
						PositionPin(pin)

						-- Apply atlas icon or fallback colored square
						local atlasIcon = atlasIconData[pinInfo[6]]
						if atlasIcon then
							local iw, ih = atlasIcon[1], atlasIcon[2]
							local l, r, t, b = atlasIcon[3], atlasIcon[4], atlasIcon[5], atlasIcon[6]
							local tex = atlasIcon[7] or wdmAtlasTex
							local hitW, hitH = atlasIcon[8] or iw, atlasIcon[9] or ih
							-- Zone crossing arrows carry their facing (radians) in field 12
							local rot = (pType == "Arrow") and (pinInfo[12] or 0) or 0
							pin:SetSize(hitW, hitH)
							pin.tex:SetSize(iw, ih)
							pin.tex:SetTexture(tex)
							pin.tex:SetVertexColor(1, 1, 1, 1)
							pin.tex:SetTexCoord(l, r, t, b)
							pin.glow:SetTexture(tex)
							pin.glow:SetTexCoord(l, r, t, b)
							pin.glow:SetAlpha(0)
							pin.hi:SetTexture(tex)
							pin.hi:SetTexCoord(l, r, t, b)
							pin.hi:SetAlpha(0.4)
							-- Rotate last (SetRotation and SetTexCoord overwrite each other), whole-texture icons only
							if rot ~= 0 then
								pin.tex:SetRotation(rot)
								pin.glow:SetRotation(rot)
								pin.hi:SetRotation(rot)
							end
						else
							pin.tex:SetTexture(flatTex)
							pin.tex:SetTexCoord(0, 1, 0, 1)
							pin.glow:SetTexture("")
							pin.glow:SetAlpha(0)
							pin.hi:SetTexture("")
							pin.hi:SetAlpha(0)
							local col = pinColors[pType]
							if col then
								pin.tex:SetVertexColor(col[1], col[2], col[3], 1)
							else
								pin.tex:SetVertexColor(1, 1, 1, 1)
							end
							pin.tex:SetRotation(0)
							pin.tex:SetSize(14, 14)
							pin:SetSize(14, 14)
						end

						-- Build tooltip: name line
						local nameText = pinInfo[4] or ""
						-- Level range (always shown for dungeons/raids)
						local isDungeon = (pType == "Dungeon" or pType == "Raid" or pType == "Dunraid")
						if isDungeon and pinInfo[7] and pinInfo[8] then
							local playerLevel = UnitLevel("player")
							local dMin, dMax = pinInfo[7], pinInfo[8]
							local color
							if playerLevel < dMin then
								color = GetQuestDifficultyColor(dMin)
							elseif playerLevel > dMax then
								color = GetQuestDifficultyColor(dMax - 2)
							else
								color = QuestDifficultyColors["difficult"]
							end
							local cs = ConvertRGBtoColorString(color)
							if dMin ~= dMax then
								nameText = nameText .. " " .. cs .. "(" .. dMin .. "-" .. dMax .. ")" .. FONT_COLOR_CODE_CLOSE
							else
								nameText = nameText .. " " .. cs .. "(" .. dMax .. ")" .. FONT_COLOR_CODE_CLOSE
							end
						end
						-- Store data on pin
						pin.name = nameText
						pin.rawName = pinInfo[4] or nameText
						pin.description = pinInfo[5]
						pin.pType = pType
						pin.coordX = pinInfo[2]
						pin.coordY = pinInfo[3]
						pin.zoneCrossingMapID = (pType == "Arrow") and pinInfo[13] or nil

						-- Show all Leatrix POI icons (arrows, dungeons, raids, boats, zeppelins, etc.) in a clean mouseover tooltip
						pin:SetScript("OnEnter", function(self)
							local tip = GameTooltip
							tip:SetOwner(self, "ANCHOR_RIGHT")
							tip:ClearLines()
							local zName = self.name or ""
							tip:AddLine(zName, 1, 0.85, 0.2)
							if self.description and self.description ~= "" then
								tip:AddLine(self.description, 0.85, 0.85, 0.9)
							end
							if self.pType == "Arrow" then
								local zd = LeaMapsLC.ZoneData and LeaMapsLC.ZoneData[zName]
								if zd then
									local minL, maxL, fish = zd[1], zd[2], zd[3]
									if minL and minL > 0 then
										local pLvl = UnitLevel("player") or 80
										local c
										if pLvl < minL then
											c = GetQuestDifficultyColor(minL)
										elseif pLvl > maxL then
											c = GetQuestDifficultyColor(maxL - 2)
										else
											c = QuestDifficultyColors["difficult"]
										end
										local lvlStr = (minL ~= maxL) and (minL .. "-" .. maxL) or tostring(maxL)
										tip:AddLine("Level " .. lvlStr, c.r, c.g, c.b)
									end
									if fish and fish ~= "" then
										tip:AddLine("Fishing: " .. fish, 0.45, 0.78, 1.0)
									end
								end
								if self.zoneCrossingMapID then
									tip:AddLine("Left-Click: View zone | Right-Click: Waypoint", 0.0, 1.0, 0.4)
								end
							elseif TomTom and TomTom.AddZWaypoint then
								tip:AddLine("Click to set TomTom waypoint", 0.0, 1.0, 0.4)
							end
							tip:SetFrameStrata("TOOLTIP")
							tip:SetFrameLevel(999)
							tip:Show()
						end)
						pin:SetScript("OnLeave", function()
							GameTooltip:Hide()
						end)

						-- Click handler: Left-Click sets TomTom waypoint on POIs (Right-Click on zone arrows; Left-Click opens destination zone)
						pin:SetScript("OnMouseUp", function(self, btn)
							if btn == "LeftButton" and self.zoneCrossingMapID then
								NavigateToMapID(self.zoneCrossingMapID)
								return
							end

							local wantWaypoint = (btn == "LeftButton" and not self.zoneCrossingMapID) or (btn == "RightButton" and self.zoneCrossingMapID)
							if wantWaypoint and TomTom and TomTom.AddZWaypoint and TomTom.SetCrazyArrow then
								local c = GetCurrentMapContinent and GetCurrentMapContinent() or 0
								local z = GetCurrentMapZone and GetCurrentMapZone() or 0
								if c > 0 and z > 0 and self.coordX and self.coordY then
									local title = self.rawName or self.name or "Waypoint"
									if self.description and self.description ~= "" then
										title = title .. " (" .. self.description .. ")"
									end
									if Questie and Questie.db and Questie.db.char then
										if Questie.db.char._pathfinder_tmp_waypoint and TomTom.RemoveWaypoint then
											TomTom:RemoveWaypoint(Questie.db.char._pathfinder_tmp_waypoint)
										end
										Questie.db.char._pathfinder_tmp_waypoint = nil
										if Questie.db.char._tom_waypoint and TomTom.RemoveWaypoint then
											TomTom:RemoveWaypoint(Questie.db.char._tom_waypoint)
										end
										Questie.db.char._tom_waypoint = nil
									end
									local uid = TomTom:AddZWaypoint(c, z, self.coordX, self.coordY, title, false)
									if uid then
										local arrival = (TomTom.profile and TomTom.profile.arrow and TomTom.profile.arrow.arrival) or 15
										TomTom:SetCrazyArrow(uid, arrival, title)
										if Questie and Questie.db and Questie.db.char then
											Questie.db.char._pathfinder_tmp_waypoint = uid
										end
									end
								end
							end
						end)

						tinsert(activePins, pin)
					end
				end
			end

			-- Refresh POI when map changes or options change
			local poiUpdateFrame = CreateFrame("FRAME")
			poiUpdateFrame:RegisterEvent("WORLD_MAP_UPDATE")
			poiUpdateFrame:SetScript("OnEvent", RefreshPOI)
			WorldMapFrame:HookScript("OnShow", RefreshPOI)
			WorldMapFrame:HookScript("OnHide", ReleaseAllPins)

			-- Re-apply the counter-scale on every zoom change (including every smooth-zoom frame)
			LeaMapsZoom.RescaleLeaPins = RescaleAllPins
			LeaMapsLC.RefreshPOI = RefreshPOI
			function LeaMapsLC.ApplyIconPack(useObsidian)
				atlasIconData = useObsidian and atlasIconDataObsidian or atlasIconDataClassic
				if LeaMapsZoom and LeaMapsZoom.ApplyPlayerArrowStyle then
					LeaMapsZoom.ApplyPlayerArrowStyle(useObsidian)
				end
				if WorldMapFrame and WorldMapFrame:IsVisible() then
					RefreshPOI()
				end
			end
			local ZoomSetDetailFrameScale = LeaMapsZoom.SetDetailFrameScale
			LeaMapsZoom.SetDetailFrameScale = function(num)
				ZoomSetDetailFrameScale(num)
				RescaleAllPins()
			end

			-- Configuration panel
			local poiFrame = LeaMapsLC:CreatePanel("Show points of interest", "poiFrame")
			LeaMapsLC:MakeTx(poiFrame, "Settings", 16, -72)
			LeaMapsLC:MakeCB(poiFrame, "ShowDungeonIcons", "Show dungeons and raids", 16, -92, false, "If checked, dungeons and raids will be shown.")
			LeaMapsLC:MakeCB(poiFrame, "ShowTravelPoints", "Show travel points for same faction", 16, -112, false, "If checked, travel points for the same faction will be shown.")
			LeaMapsLC:MakeCB(poiFrame, "ShowTravelOpposing", "Show travel points for opposing faction", 16, -132, false, "If checked, travel points for the opposing faction will be shown.")
			LeaMapsLC:MakeCB(poiFrame, "ShowZoneCrossings", "Show zone crossings", 16, -152, false, "If checked, zone crossings will be shown.")
			LeaMapsLC:MakeCB(poiFrame, "ShowSpiritHealers", "Show spirit healers", 16, -172, false, "If checked, spirit healers will be shown.")

			local function SetPointsOfInterest()
				RefreshPOI()
			end

			LeaMapsCB["ShowPointsOfInterest"]:HookScript("OnClick", SetPointsOfInterest)
			LeaMapsCB["ShowDungeonIcons"]:HookScript("OnClick", SetPointsOfInterest)
			LeaMapsCB["ShowTravelPoints"]:HookScript("OnClick", SetPointsOfInterest)
			LeaMapsCB["ShowTravelOpposing"]:HookScript("OnClick", SetPointsOfInterest)
			LeaMapsCB["ShowSpiritHealers"]:HookScript("OnClick", SetPointsOfInterest)
			LeaMapsCB["ShowZoneCrossings"]:HookScript("OnClick", SetPointsOfInterest)

			poiFrame.b:HookScript("OnClick", function()
				poiFrame:Hide()
				LeaMapsLC["PageF"]:Show()
			end)
			poiFrame.r:HookScript("OnClick", function()
				LeaMapsLC["ShowDungeonIcons"] = "On"
				LeaMapsLC["ShowTravelPoints"] = "On"
				LeaMapsLC["ShowTravelOpposing"] = "Off"
				LeaMapsLC["ShowSpiritHealers"] = "Off"
				LeaMapsLC["ShowZoneCrossings"] = "On"
				SetPointsOfInterest()
				poiFrame:Hide(); poiFrame:Show()
			end)
			LeaMapsCB["ShowPointsOfInterestBtn"]:HookScript("OnClick", function()
				if IsShiftKeyDown() and IsControlKeyDown() then
					LeaMapsLC["ShowDungeonIcons"] = "On"
					LeaMapsLC["ShowTravelPoints"] = "On"
					LeaMapsLC["ShowTravelOpposing"] = "Off"
					LeaMapsLC["ShowSpiritHealers"] = "Off"
					LeaMapsLC["ShowZoneCrossings"] = "On"
					SetPointsOfInterest()
					if poiFrame:IsShown() then poiFrame:Hide(); poiFrame:Show() end
				else
					poiFrame:Show()
					LeaMapsLC["PageF"]:Hide()
				end
			end)
		end

		----------------------------------------------------------------------
		-- Show unexplored areas
		----------------------------------------------------------------------

		do

			local tintFrame = LeaMapsLC:CreatePanel("Show unexplored areas", "tintFrame")

			LeaMapsLC:MakeTx(tintFrame, "Settings", 16, -72)
			LeaMapsLC:MakeWD(tintFrame, "Choose how areas you have not discovered yet are shown.", 16, -92)
			LeaMapsLC:MakeCB(tintFrame, "RevTint", "Tint unexplored areas", 16, -122, false, "If checked, areas you have not discovered yet will be tinted with the colour below.  Areas you have discovered are always shown normally.")
			LeaMapsLC:MakeSL(tintFrame, "tintRed", "Red", "Drag to set the amount of red.", 0, 1, 0.1, 36, -182, "%.1f")
			LeaMapsLC:MakeSL(tintFrame, "tintGreen", "Green", "Drag to set the amount of green.", 0, 1, 0.1, 36, -232, "%.1f")
			LeaMapsLC:MakeSL(tintFrame, "tintBlue", "Blue", "Drag to set the amount of blue.", 0, 1, 0.1, 206, -182, "%.1f")
			LeaMapsLC:MakeSL(tintFrame, "tintAlpha", "Opacity", "Drag to set the opacity.", 0.1, 1, 0.1, 206, -232, "%.1f")

			-- Preview colour block
			local prvTitle = LeaMapsLC:MakeWD(tintFrame, "Preview", 386, -160)
			tintFrame.preview = tintFrame:CreateTexture(nil, "ARTWORK")
			tintFrame.preview:SetSize(50, 50)
			tintFrame.preview:SetPoint("TOPLEFT", prvTitle, "TOPLEFT", 0, -20)

			local function SetTintCol()
				-- 3.3.5a has no SetColorTexture, SetTexture takes the colour directly
				tintFrame.preview:SetTexture(LeaMapsLC["tintRed"], LeaMapsLC["tintGreen"], LeaMapsLC["tintBlue"], LeaMapsLC["tintAlpha"])

				-- Show slider values as percentages
				LeaMapsCB["tintRed"].f:SetFormattedText("%.0f%%", LeaMapsLC["tintRed"] * 100)
				LeaMapsCB["tintGreen"].f:SetFormattedText("%.0f%%", LeaMapsLC["tintGreen"] * 100)
				LeaMapsCB["tintBlue"].f:SetFormattedText("%.0f%%", LeaMapsLC["tintBlue"] * 100)
				LeaMapsCB["tintAlpha"].f:SetFormattedText("%.0f%%", LeaMapsLC["tintAlpha"] * 100)

				-- Enable the colour controls only while tinting is enabled
				local enabled = LeaMapsLC["RevTint"] == "On"
				for k, field in pairs({"tintRed", "tintGreen", "tintBlue", "tintAlpha"}) do
					if enabled then
						LeaMapsCB[field]:Enable(); LeaMapsCB[field]:SetAlpha(1.0)
					else
						LeaMapsCB[field]:Disable(); LeaMapsCB[field]:SetAlpha(0.3)
					end
				end
				if enabled then
					prvTitle:SetAlpha(1.0); tintFrame.preview:SetAlpha(1.0)
				else
					prvTitle:SetAlpha(0.3); tintFrame.preview:SetAlpha(0.3)
				end

				-- Recolour the overlays already on screen
				LeaMapsFC.ApplyTint()
			end

			LeaMapsCB["RevTint"]:HookScript("OnClick", SetTintCol)
			LeaMapsCB["tintRed"]:HookScript("OnValueChanged", SetTintCol)
			LeaMapsCB["tintGreen"]:HookScript("OnValueChanged", SetTintCol)
			LeaMapsCB["tintBlue"]:HookScript("OnValueChanged", SetTintCol)
			LeaMapsCB["tintAlpha"]:HookScript("OnValueChanged", SetTintCol)
			SetTintCol()

			tintFrame.b:HookScript("OnClick", function()
				tintFrame:Hide()
				LeaMapsLC["PageF"]:Show()
			end)
			tintFrame.r:HookScript("OnClick", function()
				LeaMapsLC["RevTint"] = "On"
				LeaMapsLC["tintRed"] = 0.6
				LeaMapsLC["tintGreen"] = 0.6
				LeaMapsLC["tintBlue"] = 1
				LeaMapsLC["tintAlpha"] = 1
				SetTintCol()
				tintFrame:Hide(); tintFrame:Show()
			end)
			LeaMapsCB["RevealMapsBtn"]:HookScript("OnClick", function()
				if IsShiftKeyDown() and IsControlKeyDown() then
					LeaMapsLC["RevTint"] = "On"
					LeaMapsLC["tintRed"] = 0.6
					LeaMapsLC["tintGreen"] = 0.6
					LeaMapsLC["tintBlue"] = 1
					LeaMapsLC["tintAlpha"] = 1
					SetTintCol()
					if tintFrame:IsShown() then tintFrame:Hide(); tintFrame:Show() end
				else
					tintFrame:Show()
					LeaMapsLC["PageF"]:Hide()
				end
			end)
		end

		----------------------------------------------------------------------
		-- Show minimap icon
		----------------------------------------------------------------------

		do
			local function MiniBtnClickFunc()
				if InterfaceOptionsFrame:IsShown() or VideoOptionsFrame:IsShown() or ChatConfigFrame:IsShown() then return end
				if LeaMapsLC:IsMapsShowing() then
					LeaMapsLC["PageF"]:Hide()
					LeaMapsLC:HideConfigPanels()
				else
					LeaMapsLC["PageF"]:Show()
				end
			end

			local ldb = LibStub("LibDataBroker-1.1", true)
			local miniButton = ldb and (ldb:GetDataObjectByName("Leatrix_Maps") or ldb:NewDataObject("Leatrix_Maps", {
				type = "data source",
				text = "Leatrix Maps",
				icon = "Interface\\AddOns\\Pathfinder\\Leatrix_Maps\\textures\\HelpIcon-Bug",
				OnClick = function(self, btn)
					MiniBtnClickFunc()
				end,
				OnTooltipShow = function(tooltip)
					if not tooltip or not tooltip.AddLine then return end
					tooltip:AddLine("Leatrix Maps")
				end,
			}))

			local icon = LibStub("LibDBIcon-1.0", true)
			if icon and miniButton and not icon:IsRegistered("Leatrix_Maps") then
				icon:Register("Leatrix_Maps", miniButton, LeaMapsDB)
			end

			local function SetLibDBIconFunc()
				if LeaMapsLC["ShowMinimapIcon"] == "On" then
					LeaMapsDB["hide"] = false
					icon:Show("Leatrix_Maps")
				else
					LeaMapsDB["hide"] = true
					icon:Hide("Leatrix_Maps")
				end
			end

			LeaMapsCB["ShowMinimapIcon"]:HookScript("OnClick", SetLibDBIconFunc)
			SetLibDBIconFunc()

			-- Force map redraw when RevealMaps is toggled (mirrors Mapster OnEnable/OnDisable)
			LeaMapsCB["RevealMaps"]:HookScript("OnClick", function()
				if WorldMapFrame:IsShown() then
					WorldMapFrame_Update()
				end
			end)
		end

		----------------------------------------------------------------------
		-- Create panel in game options panel
		----------------------------------------------------------------------

		do
			local interPanel = CreateFrame("FRAME")
			interPanel.name = "Leatrix Maps"

			local maintitle = LeaMapsLC:MakeTx(interPanel, "Leatrix Maps", 0, 0)
			maintitle:SetFont(maintitle:GetFont(), 72)
			maintitle:ClearAllPoints()
			maintitle:SetPoint("TOP", 0, -72)

			local expTitle = LeaMapsLC:MakeTx(interPanel, "Wrath of the Lich King (3.3.5a)", 0, 0)
			expTitle:SetFont(expTitle:GetFont(), 24)
			expTitle:ClearAllPoints()
			expTitle:SetPoint("TOP", 0, -152)

			local subTitle = LeaMapsLC:MakeTx(interPanel, "www.leatrix.com", 0, 0)
			subTitle:SetFont(subTitle:GetFont(), 20)
			subTitle:ClearAllPoints()
			subTitle:SetPoint("BOTTOM", 0, 72)

			local slashTitle = LeaMapsLC:MakeTx(interPanel, "/ltm", 0, 0)
			slashTitle:SetFont(slashTitle:GetFont(), 72)
			slashTitle:ClearAllPoints()
			slashTitle:SetPoint("BOTTOM", subTitle, "TOP", 0, 40)

			local pTex = interPanel:CreateTexture(nil, "BACKGROUND")
			pTex:SetAllPoints()
			pTex:SetTexture("Interface\\GLUES\\Models\\UI_MainMenu\\swordgradient2")
			pTex:SetAlpha(0.2)
			pTex:SetTexCoord(0, 1, 1, 0)

			InterfaceOptions_AddCategory(interPanel)
		end

		----------------------------------------------------------------------
		-- Add zone map dropdown to main panel (battlefield minimap toggle)
		----------------------------------------------------------------------

		do
			LeaMapsLC:CreateDropDown("ZoneMapMenu", "Zone Map", LeaMapsLC["PageF"], 146, "TOPLEFT", 16, -372, {L["Never"], L["Battlegrounds"], L["Always"]}, L["Choose where the zone map should be shown."])

			local function SetZoneMapStyle()
				local zoneMapSetting = LeaMapsLC["ZoneMapMenu"]
				SetCVar("showBattlefieldMinimap", zoneMapSetting - 1)
				_G.SHOW_BATTLEFIELD_MINIMAP = tostring(zoneMapSetting - 1)
				-- 3.3.5a has no DoesInstanceTypeMatchBattlefieldMapSettings
				if zoneMapSetting == 3 or zoneMapSetting == 2 and select(2, IsInInstance()) == "pvp" then
					if not BattlefieldMinimap then
						BattlefieldMinimap_LoadUI()
					end
					BattlefieldMinimap:Show()
				else
					if BattlefieldMinimap then
						BattlefieldMinimap:Hide()
					end
				end
			end

			SetZoneMapStyle()
			LeaMapsCB["ListFrameZoneMapMenu"]:HookScript("OnHide", function()
				SetZoneMapStyle()
				LeaMapsLC:ReloadCheck()
			end)
		end

		----------------------------------------------------------------------
		-- Enhance battlefield map
		----------------------------------------------------------------------

		if LeaMapsLC["EnhanceBattleMap"] == "On" then

			if not BattlefieldMinimap then BattlefieldMinimap_LoadUI() end

			local battleFrame = LeaMapsLC:CreatePanel("Enhance battlefield map", "battleFrame")

			LeaMapsLC:MakeTx(battleFrame, "Settings", 16, -72)
			LeaMapsLC:MakeCB(battleFrame, "UnlockBattlefield", "Unlock battlefield map", 16, -92, false, "If checked, you can move the battlefield map by dragging any of its borders.")
			LeaMapsLC:MakeSL(battleFrame, "BattleGroupIconSize", "Group Icons", "Drag to set the group icon size.", 12, 48, 1, 206, -172, "%.0f")
			LeaMapsLC:MakeSL(battleFrame, "BattleMapSize", "Map Size", "Drag to set the battlefield map size.", 150, 1200, 1, 36, -172, "%.0f")
			LeaMapsLC:MakeSL(battleFrame, "BattleMapOpacity", "Map Opacity", "Drag to set the battlefield map opacity.", 0.1, 1, 0.1, 36, -232, "%.0f")

			BattlefieldMinimapTab:Hide()
			hooksecurefunc(BattlefieldMinimapTab, "Show", BattlefieldMinimapTab.Hide)

			-- 3.3.5a hangs the map below its tab, so move the tab
			BattlefieldMinimap:EnableMouse(true)
			BattlefieldMinimapTab:SetMovable(true)
			BattlefieldMinimap:SetScript("OnMouseDown", function(self, btn)
				if btn == "LeftButton" and LeaMapsLC["UnlockBattlefield"] == "On" then
					BattlefieldMinimapTab:StartMoving()
				end
			end)
			BattlefieldMinimap:SetScript("OnMouseUp", function(self, btn)
				if btn == "LeftButton" then
					BattlefieldMinimapTab:StopMovingOrSizing()
				elseif btn == "RightButton" then
					ToggleDropDownMenu(1, nil, BattlefieldMinimapTabDropDown, self:GetName(), 0, -4)
				end
			end)

			battleFrame:HookScript("OnShow", function()
				LeaMapsLC.BFMapWasShown = BattlefieldMinimap:IsShown()
				BattlefieldMinimap:Show()
			end)
			battleFrame:HookScript("OnHide", function()
				if not LeaMapsLC.BFMapWasShown then BattlefieldMinimap:Hide() end
			end)

			-- Map size (225 is the 3.3.5a default width)
			local baseWidth = BattlefieldMinimap:GetWidth()
			if not baseWidth or baseWidth == 0 then baseWidth = 225 end
			local function SetMapSize()
				LeaMapsCB["BattleMapSize"].f:SetFormattedText("%.0f", LeaMapsLC["BattleMapSize"])
				BattlefieldMinimap:SetScale(LeaMapsLC["BattleMapSize"] / baseWidth)
			end
			LeaMapsCB["BattleMapSize"]:HookScript("OnValueChanged", SetMapSize)
			SetMapSize()

			local function DoMapOpacity()
				LeaMapsCB["BattleMapOpacity"].f:SetFormattedText("%.0f%%", LeaMapsLC["BattleMapOpacity"] * 100)
				BattlefieldMinimapOptions.opacity = 1 - LeaMapsLC["BattleMapOpacity"]
				BattlefieldMinimap_UpdateOpacity(BattlefieldMinimapOptions.opacity)
			end
			LeaMapsCB["BattleMapOpacity"]:HookScript("OnValueChanged", DoMapOpacity)
			DoMapOpacity()

			local function SetIconSize()
				local size = LeaMapsLC["BattleGroupIconSize"]
				LeaMapsCB["BattleGroupIconSize"].f:SetText(size .. " (" .. string.format("%.0f%%", size / 12 * 100) .. ")")
				for i = 1, MAX_RAID_MEMBERS do
					local party, raid = _G["BattlefieldMinimapParty" .. i], _G["BattlefieldMinimapRaid" .. i]
					if party then party:SetSize(size, size) end
					if raid then raid:SetSize(size, size) end
				end
			end
			LeaMapsCB["BattleGroupIconSize"]:HookScript("OnValueChanged", SetIconSize)
			SetIconSize()

			battleFrame.b:HookScript("OnClick", function()
				battleFrame:Hide()
				LeaMapsLC["PageF"]:Show()
			end)

			battleFrame.r:HookScript("OnClick", function()
				LeaMapsLC["UnlockBattlefield"] = "On"
				LeaMapsLC["BattleGroupIconSize"] = 12
				LeaMapsLC["BattleMapSize"] = 225
				LeaMapsLC["BattleMapOpacity"] = 1
				SetIconSize()
				SetMapSize()
				DoMapOpacity()
				battleFrame:Hide(); battleFrame:Show()
			end)

			LeaMapsCB["EnhanceBattleMapBtn"]:HookScript("OnClick", function()
				if IsShiftKeyDown() and IsControlKeyDown() then
					LeaMapsLC["UnlockBattlefield"] = "On"
					LeaMapsLC["BattleGroupIconSize"] = 12
					LeaMapsLC["BattleMapSize"] = 225
					LeaMapsLC["BattleMapOpacity"] = 1
					SetIconSize()
					SetMapSize()
					DoMapOpacity()
					if battleFrame:IsShown() then battleFrame:Hide(); battleFrame:Show(); end
				else
					battleFrame:Show()
					LeaMapsLC["PageF"]:Hide()
				end
			end)

		end

		----------------------------------------------------------------------
		-- Resize handle (bottom-left), only shown when the map frame is unlocked
		----------------------------------------------------------------------

		if customMap then
			local mapLeft, mapTop, mapNormalScale, mapEffectiveScale, moveDistance = 0, 0, 1, 1, 0

			local function SaveMapScale()
				local scale = WorldMapFrame:GetScale()
				LeaMapsLC["MapScale"] = scale * WORLDMAP_WINDOWED_SIZE
				WorldMapScreenAnchor.preferredMinimodeScale = scale
				if WorldMapFrame:IsShown() and WorldMapFrame_UpdateQuests() > 0 then
					LeaMapsZoom.RedrawSelectedQuest()
				end
			end

			local function GetScaleDist()
				local x, y = GetCursorPosition()
				x = x / mapEffectiveScale - mapLeft
				y = mapTop - y / mapEffectiveScale
				return math.sqrt(x * x + y * y)
			end

			-- Minimal Obsidian Resize Grip tucked into bottom-right of PathfinderMapBottomBar
			local scaleHandle = CreateFrame("Frame", nil, mapBottomBar)
			scaleHandle:SetSize(16, 16)
			scaleHandle:SetPoint("BOTTOMRIGHT", mapBottomBar, "BOTTOMRIGHT", -2, 2)
			scaleHandle:SetFrameStrata("FULLSCREEN_DIALOG")
			scaleHandle:SetFrameLevel(mapBottomBar:GetFrameLevel() + 10)

			local scaleHandleTex = scaleHandle:CreateTexture(nil, "OVERLAY")
			scaleHandleTex:SetAllPoints()
			scaleHandleTex:SetTexture(OBS_MEDIA .. "ResizeGrip.tga")
			scaleHandleTex:SetVertexColor(0.55, 0.60, 0.72, 0.70)

			-- Mouse-capture frame (sits on top of handle, expands to UIParent during drag)
			local scaleMouse = CreateFrame("Frame", nil, mapBottomBar)
			scaleMouse:SetFrameStrata("FULLSCREEN_DIALOG")
			scaleMouse:SetFrameLevel(mapBottomBar:GetFrameLevel() + 15)
			scaleMouse:SetAllPoints(scaleHandle)
			scaleMouse:EnableMouse(true)
			scaleMouse:SetHitRectInsets(-4, 0, -4, 0)

			scaleMouse:SetScript("OnEnter", function() scaleHandleTex:SetVertexColor(1, 1, 1, 1) end)
			scaleMouse:SetScript("OnLeave", function() scaleHandleTex:SetVertexColor(0.55, 0.60, 0.72, 0.70) end)

			scaleMouse:SetScript("OnMouseDown", function(frame)
				mapLeft          = WorldMapFrame:GetLeft()
				mapTop           = WorldMapFrame:GetTop()
				mapNormalScale   = WorldMapFrame:GetScale()
				mapEffectiveScale = WorldMapFrame:GetEffectiveScale()
				moveDistance     = GetScaleDist()
				if moveDistance < 1 then moveDistance = 1 end
				frame:SetScript("OnUpdate", function()
					local scale = GetScaleDist() / moveDistance * mapNormalScale
					scale = math.max(0.2 / WORLDMAP_WINDOWED_SIZE, math.min(3.0 / WORLDMAP_WINDOWED_SIZE, scale))
					WorldMapFrame:SetScale(scale)
					local s = mapNormalScale / scale
					WorldMapFrame:ClearAllPoints()
					WorldMapFrame:SetPoint("TOPLEFT", UIParent, "TOPLEFT",
						mapLeft * s, (mapTop - UIParent:GetHeight() / mapNormalScale) * s)
				end)
				frame:SetAllPoints(UIParent)
			end)
			scaleMouse:SetScript("OnMouseUp", function(frame)
				frame:SetScript("OnUpdate", nil)
				frame:SetAllPoints(scaleHandle)
				SaveMapScale()
				LeaMapsLC["MapPosA"], void, LeaMapsLC["MapPosR"], LeaMapsLC["MapPosX"], LeaMapsLC["MapPosY"] = WorldMapFrame:GetPoint()
			end)

			-- Show/hide handle: only in windowed (mini) mode when unlocked
			local function UpdateScaleHandle()
				if LeaMapsLC["UnlockMapFrame"] == "On" and
				   WORLDMAP_SETTINGS and WORLDMAP_SETTINGS.size == WORLDMAP_WINDOWED_SIZE then
					scaleHandle:Show(); scaleMouse:Show()
				else
					scaleHandle:Hide(); scaleMouse:Hide()
				end
			end
			LeaMapsCB["UnlockMapFrame"]:HookScript("OnClick", UpdateScaleHandle)
			WorldMapFrame:HookScript("OnShow", UpdateScaleHandle)
			UpdateScaleHandle()

			-- Ctrl+mouse wheel scaling in the zoom module changes the frame scale too
			WorldMapScrollFrame:HookScript("OnMouseWheel", function()
				if IsControlKeyDown() and WORLDMAP_SETTINGS.size == WORLDMAP_WINDOWED_SIZE then
					SaveMapScale()
				end
			end)

			-- Restore scale from previous session
			LeaMapsLC:ApplyMapScale()

			-- Map scale slider in the unlock panel
			LeaMapsCB["MapScale"]:HookScript("OnValueChanged", function()
				LeaMapsCB["MapScale"].f:SetFormattedText("%.0f%%", LeaMapsLC["MapScale"] * 100)
				LeaMapsLC:ApplyMapScale()
			end)
		end

		----------------------------------------------------------------------
		-- Final code
		----------------------------------------------------------------------

		-- Show first run message
		if not LeaMapsDB["FirstRunMessageSeen"] then
			LeaMapsLC:Print(L["Enter"] .. " |cff00ff00" .. "/ltm" .. "|r " .. L["or click the minimap button to open Leatrix Maps."])
			LeaMapsDB["FirstRunMessageSeen"] = true
		end

		-- Release memory
		LeaMapsLC.MainFunc = nil

	end

	----------------------------------------------------------------------
	-- L10: Functions
	----------------------------------------------------------------------

	-- Add textures to panels
	function LeaMapsLC:CreateBar(name, parent, width, height, anchor, r, g, b, alp, tex, desat)
		local ft = parent:CreateTexture(nil, "BORDER")
		ft:SetTexture(tex)
		if desat and ft.SetDesaturated then
			ft:SetDesaturated(true)
		end
		ft:SetSize(width, height)
		ft:SetPoint(anchor)
		ft:SetVertexColor(r, g, b, alp)
		if name == "MainTexture" then
			ft:SetTexCoord(0.09, 1, 0, 1)
		end
	end

	-- Create a configuration panel
	function LeaMapsLC:CreatePanel(title, globref)
		local Side = CreateFrame("Frame", nil, UIParent)
		_G["LeaMapsGlobalPanel_" .. globref] = Side
		table.insert(UISpecialFrames, "LeaMapsGlobalPanel_" .. globref)
		tinsert(LeaConfigList, Side)

		Side:Hide()
		Side:SetSize(470, 480)
		Side:SetClampedToScreen(true)
		Side:SetFrameStrata("FULLSCREEN_DIALOG")
		Side:SetFrameLevel(20)

		Side.t = Side:CreateTexture(nil, "BACKGROUND")
		Side.t:SetAllPoints()
		Side.t:SetTexture("Interface\\ChatFrame\\ChatFrameBackground")
		Side.t:SetVertexColor(0.05, 0.05, 0.05)
		Side.t:SetAlpha(0.9)

		Side.c = CreateFrame("Button", nil, Side, "UIPanelCloseButton")
		Side.c:SetSize(30, 30)
		Side.c:SetPoint("TOPRIGHT", 0, 0)
		Side.c:SetScript("OnClick", function() Side:Hide() end)

		Side.r = LeaMapsLC:CreateButton("ResetButton", Side, "Reset", "BOTTOMLEFT", 16, 60, 25, "Click to reset the settings on this page.")
		Side.b = LeaMapsLC:CreateButton("BackButton", Side, "Back to Main Menu", "BOTTOMRIGHT", -16, 60, 25, "Click to return to the main menu.")

		local reloadb = LeaMapsLC:CreateButton("ConfigReload", Side, "Reload", "BOTTOMRIGHT", -16, 10, 25, LeaMapsCB["ReloadUIButton"].tiptext)
		LeaMapsLC:LockItem(reloadb, true)
		reloadb:SetScript("OnClick", ReloadUI)

		reloadb.f = reloadb:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
		reloadb.f:SetHeight(32)
		reloadb.f:SetPoint("RIGHT", reloadb, "LEFT", -10, 0)
		reloadb.f:SetText(LeaMapsCB["ReloadUIButton"].f:GetText())
		reloadb.f:Hide()

		LeaMapsCB["ReloadUIButton"]:HookScript("OnEnable", function()
			LeaMapsLC:LockItem(reloadb, false)
			reloadb.f:Show()
		end)
		LeaMapsCB["ReloadUIButton"]:HookScript("OnDisable", function()
			LeaMapsLC:LockItem(reloadb, true)
			reloadb.f:Hide()
		end)

		LeaMapsLC:CreateBar("FootTexture", Side, 470, 48, "BOTTOM", 0.5, 0.5, 0.5, 1.0, "Interface\\AchievementFrame\\UI-Achievement-Parchment-Horizontal", true)
		LeaMapsLC:CreateBar("MainTexture", Side, 470, 433, "TOPRIGHT", 0.7, 0.7, 0.7, 0.7, "Interface\\AchievementFrame\\UI-Achievement-Parchment-Horizontal", true)

		Side:EnableMouse(true)
		Side:SetMovable(true)
		Side:RegisterForDrag("LeftButton")
		Side:SetScript("OnDragStart", Side.StartMoving)
		Side:SetScript("OnDragStop", function()
			Side:StopMovingOrSizing()
			Side:SetUserPlaced(false)
			LeaMapsLC["MainPanelA"], void, LeaMapsLC["MainPanelR"], LeaMapsLC["MainPanelX"], LeaMapsLC["MainPanelY"] = Side:GetPoint()
		end)

		Side:SetScript("OnShow", function()
			Side:ClearAllPoints()
			Side:SetPoint(LeaMapsLC["MainPanelA"], UIParent, LeaMapsLC["MainPanelR"], LeaMapsLC["MainPanelX"], LeaMapsLC["MainPanelY"])
		end)

		Side.f = Side:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
		Side.f:SetPoint("TOPLEFT", 16, -16)
		Side.f:SetText(L[title])

		Side.v = Side:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		Side.v:SetHeight(32)
		Side.v:SetPoint("TOPLEFT", Side.f, "BOTTOMLEFT", 0, -8)
		Side.v:SetPoint("RIGHT", Side, -32, 0)
		Side.v:SetJustifyH("LEFT"); Side.v:SetJustifyV("TOP")
		Side.v:SetText(L["Configuration Panel"])

		LeaMapsLC["PageF"]:HookScript("OnShow", function()
			if Side:IsShown() then LeaMapsLC["PageF"]:Hide() end
		end)

		return Side
	end

	-- Hide configuration panels
	function LeaMapsLC:HideConfigPanels()
		for k, v in pairs(LeaConfigList) do
			v:Hide()
		end
	end

	-- Find out if Leatrix Maps is showing
	function LeaMapsLC:IsMapsShowing()
		if LeaMapsLC["PageF"]:IsShown() then return true end
		for k, v in pairs(LeaConfigList) do
			if v:IsShown() then return true end
		end
	end

	-- Load a string variable (On/Off)
	function LeaMapsLC:LoadVarChk(var, def)
		if LeaMapsDB[var] and type(LeaMapsDB[var]) == "string" and (LeaMapsDB[var] == "On" or LeaMapsDB[var] == "Off") then
			LeaMapsLC[var] = LeaMapsDB[var]
		else
			LeaMapsLC[var] = def
			LeaMapsDB[var] = def
		end
	end

	-- Load a numeric variable
	function LeaMapsLC:LoadVarNum(var, def, valmin, valmax)
		if LeaMapsDB[var] and type(LeaMapsDB[var]) == "number" and LeaMapsDB[var] >= valmin and LeaMapsDB[var] <= valmax then
			LeaMapsLC[var] = LeaMapsDB[var]
		else
			LeaMapsLC[var] = def
			LeaMapsDB[var] = def
		end
	end

	-- Load an anchor variable
	function LeaMapsLC:LoadVarAnc(var, def)
		local valid = {CENTER=1,TOP=1,BOTTOM=1,LEFT=1,RIGHT=1,TOPLEFT=1,TOPRIGHT=1,BOTTOMLEFT=1,BOTTOMRIGHT=1}
		if LeaMapsDB[var] and type(LeaMapsDB[var]) == "string" and valid[LeaMapsDB[var]] then
			LeaMapsLC[var] = LeaMapsDB[var]
		else
			LeaMapsLC[var] = def
			LeaMapsDB[var] = def
		end
	end

	-- Checkbox tooltip
	function LeaMapsLC:TipSee()
		GameTooltip:SetOwner(self, "ANCHOR_NONE")
		local parent = self:GetParent()
		local pscale = parent:GetEffectiveScale()
		local gscale = UIParent:GetEffectiveScale()
		local tscale = GameTooltip:GetEffectiveScale()
		local gap = ((UIParent:GetRight() * gscale) - (parent:GetRight() * pscale))
		if gap < (250 * tscale) then
			GameTooltip:SetPoint("TOPRIGHT", parent, "TOPLEFT", 0, 0)
		else
			GameTooltip:SetPoint("TOPLEFT", parent, "TOPRIGHT", 0, 0)
		end
		GameTooltip:SetText(self.tiptext, nil, nil, nil, nil, true)
	end

	-- Button/dropdown tooltip
	function LeaMapsLC:ShowTooltip()
		GameTooltip:SetOwner(self, "ANCHOR_NONE")
		local parent = LeaMapsLC["PageF"]
		local pscale = parent:GetEffectiveScale()
		local gscale = UIParent:GetEffectiveScale()
		local tscale = GameTooltip:GetEffectiveScale()
		local gap = ((UIParent:GetRight() * gscale) - (LeaMapsLC["PageF"]:GetRight() * pscale))
		if gap < (250 * tscale) then
			GameTooltip:SetPoint("TOPRIGHT", parent, "TOPLEFT", 0, 0)
		else
			GameTooltip:SetPoint("TOPLEFT", parent, "TOPRIGHT", 0, 0)
		end
		GameTooltip:SetText(self.tiptext, nil, nil, nil, nil, true)
	end

	-- Print text
	function LeaMapsLC:Print(text)
		DEFAULT_CHAT_FRAME:AddMessage(L[text] or text, 1.0, 0.85, 0.0)
	end

	-- The windowed map is drawn at WORLDMAP_WINDOWED_SIZE, divide it out to match BCA
	function LeaMapsLC:ApplyMapScale()
		local scale = LeaMapsLC["MapScale"] / WORLDMAP_WINDOWED_SIZE
		WorldMapFrame:SetScale(scale)
		WorldMapScreenAnchor.preferredMinimodeScale = scale
	end

	-- Lock/unlock an item
	-- 3.3.5a: Disable() crashes on anonymous UIPanelButtonTemplate buttons, so use EnableMouse and alpha
	function LeaMapsLC:LockItem(item, lock)
		if lock then
			item:EnableMouse(false)
			item:SetAlpha(0.3)
		else
			item:EnableMouse(true)
			item:SetAlpha(1.0)
		end
	end

	-- Lock state for configuration buttons
	function LeaMapsLC:LockOption(option, item, reloadreq)
		if reloadreq then
			if LeaMapsLC[option] ~= LeaMapsDB[option] or LeaMapsLC[option] == "Off" then
				LeaMapsLC:LockItem(LeaMapsCB[item], true)
			else
				LeaMapsLC:LockItem(LeaMapsCB[item], false)
			end
		else
			if LeaMapsLC[option] == "Off" then
				LeaMapsLC:LockItem(LeaMapsCB[item], true)
			else
				LeaMapsLC:LockItem(LeaMapsCB[item], false)
			end
		end
	end

	-- Set lock state for all configuration buttons
	function LeaMapsLC:SetDim()
		LeaMapsLC:LockOption("ShowPointsOfInterest", "ShowPointsOfInterestBtn", false)
		LeaMapsLC:LockOption("ShowZoneLevels", "ShowZoneLevelsBtn", false)
		LeaMapsLC:LockOption("UnlockMapFrame", "UnlockMapFrameBtn", false)
		LeaMapsLC:LockOption("SetMapOpacity", "SetMapOpacityBtn", true)
		LeaMapsLC:LockOption("RevealMaps", "RevealMapsBtn", false)
		LeaMapsLC:LockOption("EnlargePlayerArrow", "EnlargePlayerArrowBtn", true)
		LeaMapsLC:LockOption("UseClassIcons", "UseClassIconsBtn", true)
		LeaMapsLC:LockOption("EnhanceBattleMap", "EnhanceBattleMapBtn", true)
		-- Keep locked while the default map is active
		if LeaMapsDB["UseDefaultMap"] == "On" then
			LeaMapsLC:LockItem(LeaMapsCB["SetMapOpacityBtn"], true)
			LeaMapsLC:LockItem(LeaMapsCB["UnlockMapFrameBtn"], true)
		end
	end

	-- Create a standard button
	function LeaMapsLC:CreateButton(name, frame, label, anchor, x, y, height, tip)
		local mbtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
		LeaMapsCB[name] = mbtn
		mbtn:SetHeight(height)
		mbtn:SetPoint(anchor, x, y)
		mbtn:SetHitRectInsets(0, 0, 0, 0)
		mbtn:SetText(L[label] or label)

		mbtn.f = mbtn:CreateFontString(nil, "ARTWORK", "GameFontNormal")
		mbtn.f:SetText(L[label] or label)
		mbtn:SetWidth(mbtn.f:GetStringWidth() + 20)

		mbtn.tiptext = L[tip] or tip
		mbtn:SetScript("OnEnter", LeaMapsLC.TipSee)
		mbtn:SetScript("OnLeave", GameTooltip_Hide)

		mbtn:SetNormalTexture("Interface\\AddOns\\Pathfinder\\Leatrix_Maps\\textures\\Leatrix_Maps.blp")
		mbtn:GetNormalTexture():SetTexCoord(0, 1, 0.25, 0.5)
		mbtn:SetHighlightTexture("Interface\\AddOns\\Pathfinder\\Leatrix_Maps\\textures\\Leatrix_Maps.blp")
		mbtn:GetHighlightTexture():SetTexCoord(0, 1, 0, 0.25)

		-- 3.3.5a: anonymous buttons don't expose Left/Middle/Right template children; skip these hooks
		mbtn:HookScript("OnShow", function()
			if mbtn.Left then mbtn.Left:Hide(); mbtn.Middle:Hide(); mbtn.Right:Hide() end
		end)

		return mbtn
	end

	-- Create a dropdown menu
	function LeaMapsLC:CreateDropDown(ddname, label, parent, width, anchor, x, y, items, tip)
		tinsert(LeaDropList, ddname)
		LeaMapsLC[ddname .. "Table"] = items

		local frame = CreateFrame("FRAME", nil, parent)
		frame:SetWidth(width); frame:SetHeight(42)
		frame:SetPoint("BOTTOMLEFT", parent, anchor, x, y)

		local dd = CreateFrame("Frame", nil, frame)
		dd:SetPoint("BOTTOMLEFT", -16, -8); dd:SetPoint("BOTTOMRIGHT", 15, -4); dd:SetHeight(32)
		frame.dd = dd

		local lt = dd:CreateTexture(nil, "ARTWORK")
		lt:SetTexture("Interface\\Glues\\CharacterCreate\\CharacterCreate-LabelFrame")
		lt:SetTexCoord(0, 0.1953125, 0, 1); lt:SetPoint("TOPLEFT", dd, 0, 17); lt:SetWidth(25); lt:SetHeight(64)

		local rt = dd:CreateTexture(nil, "BORDER")
		rt:SetTexture("Interface\\Glues\\CharacterCreate\\CharacterCreate-LabelFrame")
		rt:SetTexCoord(0.8046875, 1, 0, 1); rt:SetPoint("TOPRIGHT", dd, 0, 17); rt:SetWidth(25); rt:SetHeight(64)

		local mt = dd:CreateTexture(nil, "BORDER")
		mt:SetTexture("Interface\\Glues\\CharacterCreate\\CharacterCreate-LabelFrame")
		mt:SetTexCoord(0.1953125, 0.8046875, 0, 1); mt:SetPoint("LEFT", lt, "RIGHT"); mt:SetPoint("RIGHT", rt, "LEFT"); mt:SetHeight(64)

		local lf = dd:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		lf:SetPoint("TOPLEFT", frame, 0, 0); lf:SetPoint("TOPRIGHT", frame, -5, 0)
		lf:SetJustifyH("LEFT"); lf:SetText(L[label] or label)

		local value = dd:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		value:SetPoint("LEFT", lt, 26, 2); value:SetPoint("RIGHT", rt, -43, 0)
		value:SetJustifyH("RIGHT"); value:SetWordWrap(false)
		dd:SetScript("OnShow", function() value:SetText(LeaMapsLC[ddname .. "Table"][LeaMapsLC[ddname]]) end)

		local dbtn = CreateFrame("Button", nil, dd)
		dbtn:SetPoint("TOPRIGHT", rt, -16, -18); dbtn:SetWidth(24); dbtn:SetHeight(24)
		dbtn:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
		dbtn:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Down")
		dbtn:SetDisabledTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Disabled")
		dbtn:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight")
		dbtn:GetHighlightTexture():SetBlendMode("ADD")
		if tip and tip ~= "" then
			dbtn.tiptext = tip
			dbtn:SetScript("OnEnter", LeaMapsLC.ShowTooltip)
			dbtn:SetScript("OnLeave", GameTooltip_Hide)
		end
		frame.btn = dbtn
		dd.Button = dbtn

		-- Dropdown list (no BackdropTemplate needed in 3.3.5 - SetBackdrop works directly)
		local ddlist = CreateFrame("Frame", nil, frame)
		LeaMapsCB["ListFrame" .. ddname] = ddlist
		ddlist:SetPoint("TOP", 0, -42)
		ddlist:SetWidth(frame:GetWidth())
		ddlist:SetHeight((#items * 16) + 16 + 16)
		ddlist:SetFrameStrata("FULLSCREEN_DIALOG")
		-- Level is relative to the parent and re-applied on show, since Blizzard shifts dropdown levels on resize
		ddlist:SetFrameLevel(frame:GetFrameLevel() + 5)
		ddlist:SetScript("OnShow", function(list)
			list:SetFrameLevel(list:GetParent():GetFrameLevel() + 5)
		end)
		ddlist:SetBackdrop({
			bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
			edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
			tile = false, tileSize = 0, edgeSize = 32,
			insets = {left=4, right=4, top=4, bottom=4}
		})
		ddlist:Hide()
		frame.bg = ddlist

		parent:HookScript("OnHide", function() ddlist:Hide() end)

		local ddlistchk = CreateFrame("FRAME", nil, ddlist)
		ddlistchk:SetHeight(16); ddlistchk:SetWidth(16)
		ddlistchk.t = ddlistchk:CreateTexture(nil, "ARTWORK")
		ddlistchk.t:SetAllPoints()
		ddlistchk.t:SetTexture("Interface\\Common\\UI-DropDownRadioChecks")
		ddlistchk.t:SetTexCoord(0, 0.5, 0.5, 1.0)

		for k, v in pairs(items) do
			local dditem = CreateFrame("Button", nil, LeaMapsCB["ListFrame" .. ddname])
			LeaMapsCB["Drop" .. ddname .. k] = dditem
			dditem:Show()
			dditem:SetWidth(ddlist:GetWidth() - 22)
			dditem:SetHeight(16)
			dditem:SetPoint("TOPLEFT", 12, -k * 16)

			dditem.f = dditem:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
			dditem.f:SetPoint("LEFT", 16, 0)
			dditem.f:SetText(items[k])
			dditem.f:SetWordWrap(false)
			dditem.f:SetJustifyH("LEFT")
			dditem.f:SetWidth(ddlist:GetWidth() - 36)

			dditem.t = dditem:CreateTexture(nil, "BACKGROUND")
			dditem.t:SetAllPoints()
			dditem.t:SetTexture("Interface\\ChatFrame\\ChatFrameBackground")
			dditem.t:SetVertexColor(0.3, 0.3, 0.0)
			dditem.t:SetAlpha(0.8)
			dditem.t:Hide()

			dditem:SetScript("OnEnter", function() dditem.t:Show() end)
			dditem:SetScript("OnLeave", function() dditem.t:Hide() end)
			dditem:SetScript("OnClick", function()
				LeaMapsLC[ddname] = k
				value:SetText(LeaMapsLC[ddname .. "Table"][k])
				ddlist._userSelected = true
				ddlist:Hide()
			end)

			dbtn:SetScript("OnClick", function()
				if ddlist:IsShown() then
					ddlist:Hide()
				else
					ddlist:Show()
					ddlistchk:SetPoint("TOPLEFT", 10, select(5, LeaMapsCB["Drop" .. ddname .. LeaMapsLC[ddname]]:GetPoint()))
					ddlistchk:Show()
				end
				for void2, v2 in pairs(LeaDropList) do
					if v2 ~= ddname then
						LeaMapsCB["ListFrame" .. v2]:Hide()
					end
				end
			end)

			dbtn:SetHitRectInsets(-width + 28, 0, 0, 0)
		end

		return frame
	end

	-- Set reload button status
	function LeaMapsLC:ReloadCheck()
		if  (LeaMapsLC["ShowZoneMenu"]    ~= LeaMapsDB["ShowZoneMenu"])
		or  (LeaMapsLC["SetMapOpacity"]   ~= LeaMapsDB["SetMapOpacity"])
		or  (LeaMapsLC["EnlargePlayerArrow"] ~= LeaMapsDB["EnlargePlayerArrow"])
		or  (LeaMapsLC["UseClassIcons"]   ~= LeaMapsDB["UseClassIcons"])
		or  (LeaMapsLC["HideTownCityIcons"] ~= LeaMapsDB["HideTownCityIcons"])
		or  (LeaMapsLC["EnhanceBattleMap"] ~= LeaMapsDB["EnhanceBattleMap"])
		or  (LeaMapsLC["AutoChangeZones"] ~= LeaMapsDB["AutoChangeZones"])
		or  (LeaMapsLC["UseDefaultMap"]   ~= LeaMapsDB["UseDefaultMap"])
		or  (LeaMapsLC["ZoneMapMenu"]     ~= LeaMapsDB["ZoneMapMenu"])
		then
			LeaMapsLC:LockItem(LeaMapsCB["ReloadUIButton"], false)
			LeaMapsCB["ReloadUIButton"].f:Show()
		else
			LeaMapsLC:LockItem(LeaMapsCB["ReloadUIButton"], true)
			LeaMapsCB["ReloadUIButton"].f:Hide()
		end
	end

	-- Create a subheading
	function LeaMapsLC:MakeTx(frame, title, x, y)
		local text = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
		text:SetPoint("TOPLEFT", x, y)
		text:SetText(L[title] or title)
		return text
	end

	-- Create descriptive text
	function LeaMapsLC:MakeWD(frame, title, x, y, width)
		local text = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		text:SetPoint("TOPLEFT", x, y)
		text:SetJustifyH("LEFT")
		text:SetText(L[title] or title)
		if width then
			text:SetWidth(width)
		else
			if text:GetWidth() > 402 then
				text:SetWidth(402)
				text:SetWordWrap(false)
			end
		end
		return text
	end

	-- Create a checkbox control
	function LeaMapsLC:MakeCB(parent, field, caption, x, y, reload, tip)
		local Cbox = CreateFrame("CheckButton", nil, parent, "ChatConfigCheckButtonTemplate")
		LeaMapsCB[field] = Cbox
		Cbox:SetPoint("TOPLEFT", x, y)
		Cbox:SetScript("OnEnter", LeaMapsLC.TipSee)
		Cbox:SetScript("OnLeave", GameTooltip_Hide)

		Cbox.f = Cbox:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		Cbox.f:SetPoint("LEFT", 24, 0)
		if reload then
			Cbox.f:SetText((L[caption] or caption) .. "*")
			Cbox.tiptext = (L[tip] or tip) .. "|n|n* " .. (L["Requires UI reload."] or "Requires UI reload.")
		else
			Cbox.f:SetText(L[caption] or caption)
			Cbox.tiptext = L[tip] or tip
		end
		Cbox.f:SetJustifyH("LEFT")
		Cbox.f:SetWordWrap(false)

		if parent == LeaMapsLC["PageF"] then
			if Cbox.f:GetWidth() > 156 then Cbox.f:SetWidth(156) end
			if Cbox.f:GetStringWidth() > 156 then
				Cbox:SetHitRectInsets(0, -146, 0, 0)
			else
				Cbox:SetHitRectInsets(0, -Cbox.f:GetStringWidth() + 4, 0, 0)
			end
		else
			if Cbox.f:GetWidth() > 322 then Cbox.f:SetWidth(322) end
			if Cbox.f:GetStringWidth() > 322 then
				Cbox:SetHitRectInsets(0, -312, 0, 0)
			else
				Cbox:SetHitRectInsets(0, -Cbox.f:GetStringWidth() + 4, 0, 0)
			end
		end

		Cbox:SetScript("OnShow", function(self)
			self:SetChecked(LeaMapsLC[field] == "On")
		end)

		Cbox:SetScript("OnClick", function()
			if Cbox:GetChecked() then
				LeaMapsLC[field] = "On"
			else
				LeaMapsLC[field] = "Off"
			end
			LeaMapsLC:SetDim()
			LeaMapsLC:ReloadCheck()
		end)
	end

	-- Create configuration gear button
	function LeaMapsLC:CfgBtn(name, parent)
		local CfgBtn = CreateFrame("BUTTON", nil, parent)
		LeaMapsCB[name] = CfgBtn
		CfgBtn:SetWidth(20)
		CfgBtn:SetHeight(20)
		local anchorParent = (WorldMapFrame and parent == WorldMapFrame) and WorldMapFrame or parent.f
		CfgBtn:SetPoint("LEFT", anchorParent, "RIGHT", 0, 0)

		local gearTex = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Icons\\tracker_settings"
		CfgBtn.t = CfgBtn:CreateTexture(nil, "BORDER")
		CfgBtn.t:SetAllPoints()
		CfgBtn.t:SetTexture(gearTex)
		CfgBtn.t:SetVertexColor(1.0, 0.82, 0, 1.0)

		CfgBtn:SetHighlightTexture(gearTex)
		CfgBtn:GetHighlightTexture():SetBlendMode("ADD")

		CfgBtn.tiptext = L["Click to configure the settings for this option."]
		CfgBtn:SetScript("OnEnter", LeaMapsLC.ShowTooltip)
		CfgBtn:SetScript("OnLeave", GameTooltip_Hide)
	end

	-- Create a slider control
	function LeaMapsLC:MakeSL(frame, field, label, caption, low, high, step, x, y, form)
		local Slider = CreateFrame("Slider", "LeaMapsGlobalSlider" .. field, frame, "OptionssliderTemplate")
		LeaMapsCB[field] = Slider
		Slider:SetMinMaxValues(low, high)
		Slider:SetValueStep(step)
		Slider:EnableMouseWheel(true)
		Slider:SetPoint("TOPLEFT", x, y)
		Slider:SetWidth(100)
		Slider:SetHeight(20)
		Slider:SetHitRectInsets(0, 0, 0, 0)
		Slider.tiptext = L[caption] or caption
		Slider:SetScript("OnEnter", LeaMapsLC.TipSee)
		Slider:SetScript("OnLeave", GameTooltip_Hide)

		_G[Slider:GetName() .. "Low"]:SetText("")
		_G[Slider:GetName() .. "High"]:SetText("")
		_G[Slider:GetName() .. "Text"]:SetText(L[label] or label)

		Slider.f = Slider:CreateFontString(nil, "BACKGROUND")
		Slider.f:SetFontObject("GameFontHighlight")
		Slider.f:SetPoint("LEFT", Slider, "RIGHT", 12, 0)
		Slider.f:SetFormattedText("%.2f", Slider:GetValue())

		Slider:SetScript("OnMouseWheel", function(self, arg1)
			if Slider:IsEnabled() then
				local s = step * arg1
				local v = self:GetValue()
				if s > 0 then self:SetValue(min(v + s, high)) else self:SetValue(max(v + s, low)) end
			end
		end)

		Slider:SetScript("OnValueChanged", function(self, value)
			local value = floor((value - low) / step + 0.5) * step + low
			Slider.f:SetFormattedText(form, value)
			LeaMapsLC[field] = value
		end)

		Slider:SetScript("OnShow", function(self)
			self:SetValue(LeaMapsLC[field])
		end)
	end

	----------------------------------------------------------------------
	-- Stop error frame
	----------------------------------------------------------------------

	local stopFrame = CreateFrame("FRAME", nil, UIParent)
	stopFrame:ClearAllPoints()
	stopFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
	stopFrame:SetSize(370, 150)
	stopFrame:SetFrameStrata("FULLSCREEN_DIALOG")
	stopFrame:SetFrameLevel(500)
	stopFrame:SetClampedToScreen(true)
	stopFrame:EnableMouse(true)
	stopFrame:SetMovable(true)
	stopFrame:Hide()
	stopFrame:RegisterForDrag("LeftButton")
	stopFrame:SetScript("OnDragStart", stopFrame.StartMoving)
	stopFrame:SetScript("OnDragStop", function()
		stopFrame:StopMovingOrSizing()
		stopFrame:SetUserPlaced(false)
	end)

	stopFrame.t = stopFrame:CreateTexture(nil, "BACKGROUND")
	stopFrame.t:SetAllPoints()
	stopFrame.t:SetTexture("Interface\\ChatFrame\\ChatFrameBackground")
	stopFrame.t:SetVertexColor(0.05, 0.05, 0.05)
	stopFrame.t:SetAlpha(0.9)

	stopFrame.mt = stopFrame:CreateTexture(nil, "BORDER")
	stopFrame.mt:SetTexture("Interface\\AchievementFrame\\UI-Achievement-Parchment-Horizontal")
	if stopFrame.mt.SetDesaturated then stopFrame.mt:SetDesaturated(true) end
	stopFrame.mt:SetSize(370, 103)
	stopFrame.mt:SetPoint("TOPRIGHT")
	stopFrame.mt:SetVertexColor(0.5, 0.5, 0.5, 1.0)

	stopFrame.ft = stopFrame:CreateTexture(nil, "BORDER")
	stopFrame.ft:SetTexture("Interface\\AchievementFrame\\UI-Achievement-Parchment-Horizontal")
	if stopFrame.ft.SetDesaturated then stopFrame.ft:SetDesaturated(true) end
	stopFrame.ft:SetSize(370, 48)
	stopFrame.ft:SetPoint("BOTTOM")
	stopFrame.ft:SetVertexColor(0.5, 0.5, 0.5, 1.0)

	LeaMapsLC:MakeTx(stopFrame, "Leatrix Maps", 16, -12)
	LeaMapsLC:MakeWD(stopFrame, "A stop error has occurred but no need to worry.  It can happen from time to time.  Click the reload button to resolve it.", 16, -32, 338)

	local stopRelBtn = LeaMapsLC:CreateButton("StopReloadButton", stopFrame, "Reload", "BOTTOMRIGHT", -16, 10, 25, "")
	stopRelBtn:SetScript("OnClick", ReloadUI)
	stopRelBtn.f = stopRelBtn:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	stopRelBtn.f:SetHeight(32)
	stopRelBtn.f:SetPoint("RIGHT", stopRelBtn, "LEFT", -10, 0)
	stopRelBtn.f:SetText(L["Your UI needs to be reloaded."])
	stopRelBtn:Hide(); stopRelBtn:Show()

	local stopFrameClose = CreateFrame("Button", nil, stopFrame, "UIPanelCloseButton")
	stopFrameClose:SetSize(30, 30)
	stopFrameClose:SetPoint("TOPRIGHT", 0, 0)

	----------------------------------------------------------------------
	-- L20: Commands
	----------------------------------------------------------------------

	local function SlashFunc(str)
		local str, arg1 = strsplit(" ", string.lower((str or ""):gsub("%s+", " ")))
		if str and str ~= "" then
			if str == "reset" then
				LeaMapsLC["MainPanelA"], LeaMapsLC["MainPanelR"], LeaMapsLC["MainPanelX"], LeaMapsLC["MainPanelY"] = "CENTER", "CENTER", 0, 0
				if LeaMapsLC["PageF"]:IsShown() then LeaMapsLC["PageF"]:Hide(); LeaMapsLC["PageF"]:Show() end
				return
			elseif str == "wipe" then
				wipe(LeaMapsDB)
				LeaMapsLC["NoSaveSettings"] = true
				ReloadUI()
			elseif str == "nosave" then
				LeaMapsLC.EventFrame:UnregisterEvent("PLAYER_LOGOUT")
				LeaMapsLC:Print("Leatrix Maps will not overwrite LeaMapsDB at next logout.")
				return
			elseif str == "map" then
				-- Print or navigate to map
				if not arg1 then
					local cont = GetCurrentMapContinent()
					local zone = GetCurrentMapZone()
					local name = GetMapInfo() or "?"
					LeaMapsLC:Print("Map: " .. name .. " (cont=" .. tostring(cont) .. " zone=" .. tostring(zone) .. ")")
				else
					-- Try to navigate by zone name (the client's own names first, then English)
					local target = arg1
					for mid, cz in pairs(mapIDToCZ) do
						if cz[3] and cz[3]:lower():find(target, 1, true) then
							NavigateToMapID(mid)
							LeaMapsLC:Print("Navigating to: " .. cz[3])
							return
						end
					end
					for name, mid in pairs(zoneNameToMapID) do
						if name:lower():find(target, 1, true) then
							NavigateToMapID(mid)
							LeaMapsLC:Print("Navigating to: " .. name)
							return
						end
					end
					LeaMapsLC:Print("Zone not found.")
				end
				return
			elseif str == "help" then
				LeaMapsLC:Print("Leatrix Maps " .. LeaMapsLC["AddonVer"])
				LeaMapsLC:Print("/ltm reset - Reset panel position.")
				LeaMapsLC:Print("/ltm wipe - Wipe all settings and reload.")
				LeaMapsLC:Print("/ltm map - Show current map info.")
				LeaMapsLC:Print("/ltm help - Show this information.")
				return
			else
				LeaMapsLC:Print("Invalid command.  Enter /ltm help for help.")
				return
			end
		else
			if InterfaceOptionsFrame:IsShown() or VideoOptionsFrame:IsShown() or ChatConfigFrame:IsShown() then return end
			if LeaMapsLC:IsMapsShowing() then
				LeaMapsLC["PageF"]:Hide()
				LeaMapsLC:HideConfigPanels()
			else
				LeaMapsLC["PageF"]:Show()
			end
		end
	end

	_G.SLASH_Leatrix_Maps1 = "/ltm"
	_G.SLASH_Leatrix_Maps2 = "/leamaps"

	SlashCmdList["Leatrix_Maps"] = function(self)
		SlashFunc(self)
		RunScript("ACTIVE_CHAT_EDIT_BOX = ACTIVE_CHAT_EDIT_BOX")
		RunScript("LAST_ACTIVE_CHAT_EDIT_BOX = LAST_ACTIVE_CHAT_EDIT_BOX")
	end

	----------------------------------------------------------------------
	-- L30: Events
	----------------------------------------------------------------------

	-- Ask to disable conflicting map addons (ElvUI, DragonUI)
	local mapConflicts = {
		{
			name = "ElvUI",
			IsActive = function()
				local E = LeaMapsLC.ElvUI
				if not E or not E.private then return false end
				local skins = E.private.skins and E.private.skins.blizzard
				local general = E.global and E.global.general
				return (E.private.worldmap and E.private.worldmap.enable)
					or (skins and skins.enable and skins.worldmap)
					or (general and general.fadeMapWhenMoving)
			end,
			DisableMap = function()
				local E = LeaMapsLC.ElvUI
				E.private.worldmap.enable = false
				E.private.skins.blizzard.worldmap = false
				E.global.general.fadeMapWhenMoving = false
			end,
		},
		{
			name = "DragonUI",
			IsActive = function()
				local D = _G.DragonUI
				return D and D.IsModuleEnabled and D:IsModuleEnabled("worldmap") and true or false
			end,
			DisableMap = function()
				local modules = _G.DragonUI.db.profile.modules
				modules.worldmap = modules.worldmap or {}
				modules.worldmap.enabled = false
			end,
		},
		{
			-- Leatrix zoom is a port of Magnify, so ask to disable it
			name = "Magnify",
			popup = "LEATRIX_MAPS_MAGNIFY_CONFLICT",
			IsActive = function()
				return IsAddOnLoaded("Magnify-WotLK")
			end,
			DisableMap = function()
				DisableAddOn("Magnify-WotLK")
			end,
		},
	}

	StaticPopupDialogs["LEATRIX_MAPS_MAP_CONFLICT"] = {
		text = L["%s's world map is enabled. It conflicts with Leatrix Maps.|n|nPlease choose which addon do you want to use for the world map:"],
		button2 = "Pathfinder",
		OnAccept = function()
			DisableAddOn(ADDON_NAME)
			ReloadUI()
		end,
		OnCancel = function(self, conflict, reason)
			-- Ignore hides that were not a button click
			if reason ~= "clicked" then return end
			conflict.DisableMap()
			ReloadUI()
		end,
		timeout = 0,
		whileDead = 1,
		hideOnEscape = false,
	}

	StaticPopupDialogs["LEATRIX_MAPS_MAGNIFY_CONFLICT"] = {
		text = L["Magnify is enabled. It conflicts with Leatrix Maps' own map zoom.|n|nPlease disable Magnify."],
		button1 = L["Disable Magnify"],
		OnAccept = function(self, conflict)
			conflict.DisableMap()
			ReloadUI()
		end,
		timeout = 0,
		whileDead = 1,
		hideOnEscape = false,
	}

	-- WDM: disable its duplicate POIs, keep the microdungeons
	local wdmOverlaps = {
		"show_taxinode", "show_taxinode_opposite",
		"show_taxinode_continent", "show_taxinode_continent_opposite",
		"show_instance", "show_zonelevel", "show_minimap",
	}

	local function DisableWDMOverlaps()
		if not IsAddOnLoaded("WDM") then return end
		local AceAddon = LibStub("AceAddon-3.0", true)
		local WDM = AceAddon and AceAddon:GetAddon("WDM", true)
		if not WDM or not WDM.db then return end
		local profile, changed = WDM.db.profile, false
		for _, key in ipairs(wdmOverlaps) do
			if profile[key] then
				profile[key] = false
				changed = true
			end
		end
		-- Its tracking menu button only toggles the options above
		if WDM_WorldMapButton then
			WDM_WorldMapButton:Hide()
			WDM_WorldMapButton.Show = function() end
		end
		if changed then
			-- Same refresh WDM's own menu uses; the minimap restyle needs a reload
			if WorldMapFrame:IsShown() then WorldMapFrame_Update() end
			LeaMapsLC:Print(L["WoW Dungeon Maps features that Leatrix Maps already provides have been disabled (dungeon interior maps are kept)."])
		end
	end

	-- Show one conflict at a time; the next one comes up after the reload
	local function CheckMapConflicts()
		for _, conflict in ipairs(mapConflicts) do
			if conflict.IsActive() then
				if conflict.popup then
					StaticPopup_Show(conflict.popup, nil, nil, conflict)
				else
					StaticPopupDialogs["LEATRIX_MAPS_MAP_CONFLICT"].button1 = conflict.name
					StaticPopup_Show("LEATRIX_MAPS_MAP_CONFLICT", conflict.name, nil, conflict)
				end
				return
			end
		end
	end

	local eFrame = CreateFrame("FRAME")
	LeaMapsLC.EventFrame = eFrame
	eFrame:RegisterEvent("ADDON_LOADED")
	eFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
	eFrame:RegisterEvent("PLAYER_LOGOUT")
	eFrame:RegisterEvent("ADDON_ACTION_FORBIDDEN")
	eFrame:SetScript("OnEvent", function(self, event, arg1)

		if event == "ADDON_LOADED" and (arg1 == "Leatrix_Maps" or arg1 == "Pathfinder") then

			-- Mechanics
			LeaMapsLC:LoadVarChk("ShowZoneMenu", "Off")
			LeaMapsLC:LoadVarChk("UnlockMapFrame", "On")
			LeaMapsLC:LoadVarAnc("MapPosA", "CENTER")
			LeaMapsLC:LoadVarAnc("MapPosR", "CENTER")
			LeaMapsLC:LoadVarNum("MapPosX", 0, -5000, 5000)
			LeaMapsLC:LoadVarNum("MapPosY", 20, -5000, 5000)
			-- Convert scales saved before ApplyMapScale
			if LeaMapsDB["MapScale"] and not LeaMapsDB["MapScaleUpstream"] then
				LeaMapsDB["MapScale"] = LeaMapsDB["MapScale"] * WORLDMAP_WINDOWED_SIZE
			end
			LeaMapsDB["MapScaleUpstream"] = true
			LeaMapsLC:LoadVarNum("MapScale", 0.9, 0.2, 3)
			LeaMapsLC:LoadVarChk("SetMapOpacity", "On")
			LeaMapsLC:LoadVarNum("stationaryOpacity", 1, 0.1, 1)
			LeaMapsLC:LoadVarNum("movingOpacity", 0.5, 0.1, 1)
			LeaMapsLC:LoadVarChk("NoFadeCursor", "On")
			LeaMapsLC:LoadVarChk("AutoChangeZones", "Off")
			LeaMapsLC:LoadVarChk("UseDefaultMap", "Off")
			LeaMapsLC:LoadVarChk("EnlargePlayerArrow", "On")
			LeaMapsLC:LoadVarNum("PlayerArrowSize", 27, 16, 64)
			LeaMapsLC:LoadVarChk("UseClassIcons", "On")
			LeaMapsLC:LoadVarNum("ClassIconSize", 12, 8, 40)
			LeaMapsLC:LoadVarChk("RememberZoom", "On")
			LeaMapsLC:LoadVarChk("IncreaseZoom", "Off")
			LeaMapsLC:LoadVarNum("IncreaseZoomMax", 2, 1, 6)
			LeaMapsLC:LoadVarNum("ZoomStep", 0.1, 0.01, 0.5)
			LeaMapsLC:LoadVarChk("CenterMapOnPlayer", "Off")

			-- Elements
			LeaMapsLC:LoadVarChk("ShowPointsOfInterest", "On")
			LeaMapsLC:LoadVarChk("ShowDungeonIcons", "On")
			LeaMapsLC:LoadVarChk("ShowTravelPoints", "On")
			LeaMapsLC:LoadVarChk("ShowTravelOpposing", "Off")
			LeaMapsLC:LoadVarChk("ShowSpiritHealers", "Off")
			LeaMapsLC:LoadVarChk("ShowZoneCrossings", "On")
			LeaMapsLC:LoadVarChk("ShowZoneLevels", "On")
			LeaMapsLC:LoadVarChk("ShowFishingLevels", "On")
			LeaMapsLC:LoadVarChk("ShowCoords", "Off")
			LeaMapsLC:LoadVarChk("ShowObjectives", "Off")
			LeaMapsLC:LoadVarChk("HideTownCityIcons", "On")

			-- More
			LeaMapsLC:LoadVarNum("ZoneMapMenu", 1, 1, 3)
			LeaMapsLC:LoadVarChk("EnhanceBattleMap", "Off")
			LeaMapsLC:LoadVarChk("UnlockBattlefield", "On")
			LeaMapsLC:LoadVarNum("BattleMapSize", 225, 150, 1200)
			LeaMapsLC:LoadVarNum("BattleGroupIconSize", 12, 12, 48)
			LeaMapsLC:LoadVarNum("BattleMapOpacity", 1, 0.1, 1)
			LeaMapsLC:LoadVarChk("ShowMinimapIcon", "On")
			LeaMapsLC:LoadVarChk("RevealMaps", "On")
			LeaMapsLC:LoadVarChk("RevTint", "On")
			LeaMapsLC:LoadVarNum("tintRed", 0.6, 0, 1)
			LeaMapsLC:LoadVarNum("tintGreen", 0.6, 0, 1)
			LeaMapsLC:LoadVarNum("tintBlue", 1, 0, 1)
			LeaMapsLC:LoadVarNum("tintAlpha", 1, 0.1, 1)

			-- Panel position
			LeaMapsLC:LoadVarAnc("MainPanelA", "CENTER")
			LeaMapsLC:LoadVarAnc("MainPanelR", "CENTER")
			LeaMapsLC:LoadVarNum("MainPanelX", 0, -5000, 5000)
			LeaMapsLC:LoadVarNum("MainPanelY", 0, -5000, 5000)

			LeaMapsLC:SetDim()

			if not LeaMapsDB["minimapPos"] then
				LeaMapsDB["minimapPos"] = 204
			end

		elseif event == "PLAYER_ENTERING_WORLD" then
			LeaMapsLC:MainFunc()
			eFrame:UnregisterEvent("PLAYER_ENTERING_WORLD")
			-- ElvUI's E.private (and DragonUI's db) are ready from PLAYER_LOGIN on
			CheckMapConflicts()
			DisableWDMOverlaps()

		elseif event == "PLAYER_LOGOUT" and not LeaMapsLC["NoSaveSettings"] then
			-- Mechanics
			LeaMapsDB["ShowZoneMenu"] = LeaMapsLC["ShowZoneMenu"]
			LeaMapsDB["UnlockMapFrame"] = LeaMapsLC["UnlockMapFrame"]
			LeaMapsDB["MapPosA"] = LeaMapsLC["MapPosA"]
			LeaMapsDB["MapPosR"] = LeaMapsLC["MapPosR"]
			LeaMapsDB["MapPosX"] = LeaMapsLC["MapPosX"]
			LeaMapsDB["MapPosY"] = LeaMapsLC["MapPosY"]
			LeaMapsDB["MapScale"] = LeaMapsLC["MapScale"]
			LeaMapsDB["SetMapOpacity"] = LeaMapsLC["SetMapOpacity"]
			LeaMapsDB["stationaryOpacity"] = LeaMapsLC["stationaryOpacity"]
			LeaMapsDB["movingOpacity"] = LeaMapsLC["movingOpacity"]
			LeaMapsDB["NoFadeCursor"] = LeaMapsLC["NoFadeCursor"]
			LeaMapsDB["AutoChangeZones"] = LeaMapsLC["AutoChangeZones"]
			LeaMapsDB["UseDefaultMap"] = LeaMapsLC["UseDefaultMap"]
			LeaMapsDB["EnlargePlayerArrow"] = LeaMapsLC["EnlargePlayerArrow"]
			LeaMapsDB["PlayerArrowSize"] = LeaMapsLC["PlayerArrowSize"]
			LeaMapsDB["UseClassIcons"] = LeaMapsLC["UseClassIcons"]
			LeaMapsDB["ClassIconSize"] = LeaMapsLC["ClassIconSize"]
			LeaMapsDB["RememberZoom"] = LeaMapsLC["RememberZoom"]
			LeaMapsDB["IncreaseZoom"] = LeaMapsLC["IncreaseZoom"]
			LeaMapsDB["IncreaseZoomMax"] = LeaMapsLC["IncreaseZoomMax"]
			LeaMapsDB["ZoomStep"] = LeaMapsLC["ZoomStep"]
			LeaMapsDB["CenterMapOnPlayer"] = LeaMapsLC["CenterMapOnPlayer"]

			-- Elements
			LeaMapsDB["ShowPointsOfInterest"] = LeaMapsLC["ShowPointsOfInterest"]
			LeaMapsDB["ShowDungeonIcons"] = LeaMapsLC["ShowDungeonIcons"]
			LeaMapsDB["ShowTravelPoints"] = LeaMapsLC["ShowTravelPoints"]
			LeaMapsDB["ShowTravelOpposing"] = LeaMapsLC["ShowTravelOpposing"]
			LeaMapsDB["ShowSpiritHealers"] = LeaMapsLC["ShowSpiritHealers"]
			LeaMapsDB["ShowZoneCrossings"] = LeaMapsLC["ShowZoneCrossings"]
			LeaMapsDB["ShowZoneLevels"] = LeaMapsLC["ShowZoneLevels"]
			LeaMapsDB["ShowFishingLevels"] = LeaMapsLC["ShowFishingLevels"]
			LeaMapsDB["ShowCoords"] = LeaMapsLC["ShowCoords"]
			LeaMapsDB["ShowObjectives"] = LeaMapsLC["ShowObjectives"]
			LeaMapsDB["HideTownCityIcons"] = LeaMapsLC["HideTownCityIcons"]

			-- More
			LeaMapsDB["ZoneMapMenu"] = LeaMapsLC["ZoneMapMenu"]
			LeaMapsDB["EnhanceBattleMap"] = LeaMapsLC["EnhanceBattleMap"]
			LeaMapsDB["UnlockBattlefield"] = LeaMapsLC["UnlockBattlefield"]
			LeaMapsDB["BattleMapSize"] = LeaMapsLC["BattleMapSize"]
			LeaMapsDB["BattleGroupIconSize"] = LeaMapsLC["BattleGroupIconSize"]
			LeaMapsDB["BattleMapOpacity"] = LeaMapsLC["BattleMapOpacity"]
			LeaMapsDB["ShowMinimapIcon"] = LeaMapsLC["ShowMinimapIcon"]
			LeaMapsDB["RevealMaps"] = LeaMapsLC["RevealMaps"]
			LeaMapsDB["RevTint"] = LeaMapsLC["RevTint"]
			LeaMapsDB["tintRed"] = LeaMapsLC["tintRed"]
			LeaMapsDB["tintGreen"] = LeaMapsLC["tintGreen"]
			LeaMapsDB["tintBlue"] = LeaMapsLC["tintBlue"]
			LeaMapsDB["tintAlpha"] = LeaMapsLC["tintAlpha"]

			-- Panel
			LeaMapsDB["MainPanelA"] = LeaMapsLC["MainPanelA"]
			LeaMapsDB["MainPanelR"] = LeaMapsLC["MainPanelR"]
			LeaMapsDB["MainPanelX"] = LeaMapsLC["MainPanelX"]
			LeaMapsDB["MainPanelY"] = LeaMapsLC["MainPanelY"]

		elseif event == "ADDON_ACTION_FORBIDDEN" and (arg1 == ADDON_NAME or arg1 == "Leatrix_Maps") then
			StaticPopup_Hide("ADDON_ACTION_FORBIDDEN")
			stopFrame:Show()
		end
	end)

	----------------------------------------------------------------------
	-- L40: Panel
	----------------------------------------------------------------------

	local PageF = CreateFrame("Frame", nil, UIParent)
	_G["LeaMapsGlobalPanel"] = PageF
	table.insert(UISpecialFrames, "LeaMapsGlobalPanel")

	LeaMapsLC["PageF"] = PageF
	PageF:SetSize(470, 480)
	PageF:Hide()
	PageF:SetFrameStrata("FULLSCREEN_DIALOG")
	PageF:SetFrameLevel(20)
	PageF:SetClampedToScreen(true)
	PageF:EnableMouse(true)
	PageF:SetMovable(true)
	PageF:RegisterForDrag("LeftButton")
	PageF:SetScript("OnDragStart", PageF.StartMoving)
	PageF:SetScript("OnDragStop", function()
		PageF:StopMovingOrSizing()
		PageF:SetUserPlaced(false)
		LeaMapsLC["MainPanelA"], void, LeaMapsLC["MainPanelR"], LeaMapsLC["MainPanelX"], LeaMapsLC["MainPanelY"] = PageF:GetPoint()
	end)

	PageF.t = PageF:CreateTexture(nil, "BACKGROUND")
	PageF.t:SetAllPoints()
	PageF.t:SetTexture("Interface\\ChatFrame\\ChatFrameBackground")
	PageF.t:SetVertexColor(0.05, 0.05, 0.05)
	PageF.t:SetAlpha(0.9)

	local MainTexture = PageF:CreateTexture(nil, "BORDER")
	MainTexture:SetTexture("Interface\\AchievementFrame\\UI-Achievement-Parchment-Horizontal")
	if MainTexture.SetDesaturated then MainTexture:SetDesaturated(true) end
	MainTexture:SetSize(470, 433)
	MainTexture:SetPoint("TOPRIGHT")
	MainTexture:SetVertexColor(0.7, 0.7, 0.7, 0.7)
	MainTexture:SetTexCoord(0.09, 1, 0, 1)

	local FootTexture = PageF:CreateTexture(nil, "BORDER")
	FootTexture:SetTexture("Interface\\AchievementFrame\\UI-Achievement-Parchment-Horizontal")
	if FootTexture.SetDesaturated then FootTexture:SetDesaturated(true) end
	FootTexture:SetSize(470, 48)
	FootTexture:SetPoint("BOTTOM")
	FootTexture:SetVertexColor(0.5, 0.5, 0.5, 1.0)

	PageF:SetScript("OnShow", function()
		PageF:ClearAllPoints()
		PageF:SetPoint(LeaMapsLC["MainPanelA"], UIParent, LeaMapsLC["MainPanelR"], LeaMapsLC["MainPanelX"], LeaMapsLC["MainPanelY"])
	end)

	PageF.mt = PageF:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	PageF.mt:SetPoint("TOPLEFT", 16, -16)
	PageF.mt:SetText("Leatrix Maps")

	PageF.v = PageF:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	PageF.v:SetHeight(32)
	PageF.v:SetPoint("TOPLEFT", PageF.mt, "BOTTOMLEFT", 0, -8)
	PageF.v:SetPoint("RIGHT", PageF, -32, 0)
	PageF.v:SetJustifyH("LEFT"); PageF.v:SetJustifyV("TOP")
	if PageF.v.SetNonSpaceWrap then PageF.v:SetNonSpaceWrap(true) end
	PageF.v:SetText(L["WC"] .. " " .. LeaMapsLC["AddonVer"])

	-- Reload button
	local reloadb = LeaMapsLC:CreateButton("ReloadUIButton", PageF, "Reload", "BOTTOMRIGHT", -16, 10, 25, "Your UI needs to be reloaded for some of the changes to take effect.")
	LeaMapsLC:LockItem(reloadb, true)
	reloadb:SetScript("OnClick", ReloadUI)

	reloadb.f = reloadb:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	reloadb.f:SetHeight(32)
	reloadb.f:SetPoint("RIGHT", reloadb, "LEFT", -10, 0)
	reloadb.f:SetText(L["Your UI needs to be reloaded."])
	reloadb.f:Hide()

	-- Close button
	local CloseB = CreateFrame("Button", nil, PageF, "UIPanelCloseButton")
	CloseB:SetSize(30, 30)
	CloseB:SetPoint("TOPRIGHT", 0, 0)

	-- Layout as in BCA
	LeaMapsLC:MakeTx(PageF, "Appearance", 16, -72)
	LeaMapsLC:MakeCB(PageF, "ShowZoneMenu", "Show zone menus", 16, -92, true, "If checked, zone and continent dropdown menus will be shown in the map frame.")
	LeaMapsLC:MakeCB(PageF, "SetMapOpacity", "Set map opacity", 16, -112, true, "If checked, you will be able to set the opacity of the map.")

	LeaMapsLC:MakeTx(PageF, "Icons", 16, -152)
	LeaMapsLC:MakeCB(PageF, "EnlargePlayerArrow", "Enlarge player arrow", 16, -172, true, "If checked, you will be able to enlarge the player arrow.")
	LeaMapsLC:MakeCB(PageF, "UseClassIcons", "Class colored icons", 16, -192, true, "If checked, group icons will use a modern, class-colored design.")

	LeaMapsLC:MakeTx(PageF, "Zoom", 16, -232)
	LeaMapsLC:MakeCB(PageF, "RememberZoom", "Remember zoom level", 16, -252, false, "If checked, opening the map will use the same zoom level from when you last closed it as long as the map zone has not changed.")
	LeaMapsLC:MakeCB(PageF, "IncreaseZoom", "Increase zoom level", 16, -272, false, "If checked, you will be able to zoom further into the world map.")
	LeaMapsLC:MakeCB(PageF, "CenterMapOnPlayer", "Center map on player", 16, -292, false, "If checked, the map will stay centered on your location as long as you are not in a dungeon.|n|nYou can hold shift while panning the map to temporarily prevent it from centering.")

	LeaMapsLC:MakeTx(PageF, "System", 225, -72)
	LeaMapsLC:MakeCB(PageF, "UnlockMapFrame", "Unlock map frame", 225, -92, false, "If checked, you will be able to scale and move the map.|n|nScale the map by dragging the scale handle in the bottom-right corner.|n|nMove the map by dragging the border and frame edges.")
	LeaMapsLC:MakeCB(PageF, "AutoChangeZones", "Auto change zones", 225, -112, true, "If checked, when your character changes zones, the map will automatically change to the new zone.")
	LeaMapsLC:MakeCB(PageF, "UseDefaultMap", "Use default map", 225, -132, true, "If checked, the default fullscreen map will be used.|n|nNote that enabling this option will lock out some of the other options.")

	LeaMapsLC:MakeTx(PageF, "Elements", 225, -172)
	LeaMapsLC:MakeCB(PageF, "RevealMaps", "Show unexplored areas", 225, -192, false, "If checked, unexplored areas of the map will be shown on the world map and the battlefield map.")
	LeaMapsLC:MakeCB(PageF, "ShowPointsOfInterest", "Show points of interest", 225, -212, false, "If checked, points of interest will be shown.")
	LeaMapsLC:MakeCB(PageF, "ShowZoneLevels", "Show zone levels", 225, -232, false, "If checked, zone, dungeon and fishing skill levels will be shown.")
	LeaMapsLC:MakeCB(PageF, "ShowCoords", "Show coordinates", 225, -252, false, "If checked, coordinates will be shown.")
	LeaMapsLC:MakeCB(PageF, "HideTownCityIcons", "Hide town and city icons", 225, -272, true, "If checked, town and city icons will not be shown on the continent maps.")
	-- 3.3.5a only
	LeaMapsLC:MakeCB(PageF, "ShowObjectives", "Show objectives", 225, -292, false, "If checked, quest objectives will be shown.")

	LeaMapsLC:MakeTx(PageF, "More", 225, -332)
	LeaMapsLC:MakeCB(PageF, "EnhanceBattleMap", "Enhance battlefield map", 225, -352, true, "If checked, you will be able to customise the battlefield map.")
	LeaMapsLC:MakeCB(PageF, "ShowMinimapIcon", "Show minimap button", 225, -372, false, "If checked, the minimap button will be shown.")

	LeaMapsLC:CfgBtn("IncreaseZoomBtn", LeaMapsCB["IncreaseZoom"])
	LeaMapsLC:CfgBtn("RevealMapsBtn", LeaMapsCB["RevealMaps"])
	LeaMapsLC:CfgBtn("EnlargePlayerArrowBtn", LeaMapsCB["EnlargePlayerArrow"])
	LeaMapsLC:CfgBtn("UseClassIconsBtn", LeaMapsCB["UseClassIcons"])
	LeaMapsLC:CfgBtn("UnlockMapFrameBtn", LeaMapsCB["UnlockMapFrame"])
	LeaMapsLC:CfgBtn("SetMapOpacityBtn", LeaMapsCB["SetMapOpacity"])
	LeaMapsLC:CfgBtn("ShowPointsOfInterestBtn", LeaMapsCB["ShowPointsOfInterest"])
	LeaMapsLC:CfgBtn("ShowZoneLevelsBtn", LeaMapsCB["ShowZoneLevels"])
	LeaMapsLC:CfgBtn("EnhanceBattleMapBtn", LeaMapsCB["EnhanceBattleMap"])

	-- Reset map position button
	local resetMapPosBtn = LeaMapsLC:CreateButton("resetMapPosBtn", PageF, "Reset Map Layout", "BOTTOMLEFT", 16, 10, 25, "Click to reset the position of the map frame.")
	resetMapPosBtn:HookScript("OnClick", function()
		if LeaMapsDB["UseDefaultMap"] == "On" then
			WorldMapScreenAnchor:ClearAllPoints()
			WorldMapScreenAnchor:SetPoint("TOPLEFT", 10, -118)
			return
		end
		LeaMapsLC["MapPosA"], LeaMapsLC["MapPosR"], LeaMapsLC["MapPosX"], LeaMapsLC["MapPosY"] = "CENTER", "CENTER", 0, 20
		LeaMapsLC["MapScale"] = 1
		LeaMapsLC:ApplyMapScale()
		WorldMapFrame:ClearAllPoints()
		WorldMapFrame:SetPoint(LeaMapsLC["MapPosA"], UIParent, LeaMapsLC["MapPosR"], LeaMapsLC["MapPosX"], LeaMapsLC["MapPosY"])
		if WorldMapTitleButton_OnDragStop then WorldMapTitleButton_OnDragStop() end
		LeaMapsLC:SetDim()
		LeaMapsLC["PageF"]:Hide(); LeaMapsLC["PageF"]:Show()
	end)

