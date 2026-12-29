----------------------------------------------------------------------
-- Pathfinder: World Map Party / Raid Corner Box (WotLK 3.3.5a)
-- Shows a compact box in the bottom-left corner of the World Map with
-- class-colored circles for every party/raid member.
--   • Hover a circle -> tooltip with name, level, class, zone, status
--   • Click a circle -> switches the World Map to that member's zone
----------------------------------------------------------------------

local ADDON_NAME = ...
local PIP_TEXTURE = "Interface\\AddOns\\" .. (ADDON_NAME or "Pathfinder") .. "\\Leatrix_Maps\\textures\\Obsidian\\GroupPip.tga"
local WHITE_TEX   = "Interface\\Buttons\\WHITE8X8"

local MAX_COLS_RAID = 10
local PIP_SIZE      = 17
local PIP_GAP       = 4
local POP_PAD       = 6

local _hudFont = nil
local function GetHUDFont()
    if _hudFont then return _hudFont end
    if _G.ElvUI and type(_G.ElvUI) == "table" then
        local E = _G.ElvUI[1]
        if E and E.media and E.media.normFont then
            _hudFont = E.media.normFont
            return _hudFont
        end
    end
    local probe = UIParent:CreateFontString(nil, "OVERLAY")
    if probe:SetFont("Interface\\AddOns\\ElvUI\\Media\\Fonts\\PTSansNarrow.ttf", 11, "") then
        probe:Hide()
        _hudFont = "Interface\\AddOns\\ElvUI\\Media\\Fonts\\PTSansNarrow.ttf"
        return _hudFont
    end
    probe:Hide()
    _hudFont = "Fonts\\ARIALN.TTF"
    return _hudFont
end

local zoneNameToMap = nil

local function BuildZoneLookup()
    if zoneNameToMap then return zoneNameToMap end
    zoneNameToMap = {}
    local continents = { GetMapContinents() }
    for c = 1, #continents do
        local zones = { GetMapZones(c) }
        for z = 1, #zones do
            local zName = zones[z]
            if zName and not zoneNameToMap[zName] then
                zoneNameToMap[zName] = { c = c, z = z }
            end
        end
    end
    return zoneNameToMap
end

local function TriggerMemberFocusZoom(unit)
    if not unit or not LeaMapsZoom or not LeaMapsZoom.SnapZoomAndEaseOut then return end
    local px, py = GetPlayerMapPosition(unit)
    if px and py and (px > 0 or py > 0) then
        LeaMapsZoom.SnapZoomAndEaseOut(px, py)
    end
end

local function FocusMemberOnMap(member)
    if not member or not member.unit then return end

    if UnitIsUnit(member.unit, "player") then
        SetMapToCurrentZone()
        TriggerMemberFocusZoom("player")
        return
    end

    if not member.online then
        print("|cff00ff00[Pathfinder]|r " .. (member.name or "Player") .. " is offline.")
        return
    end

    -- 1. Fast path: exact zone name lookup (always available in raids)
    if member.zone and member.zone ~= "" then
        local lookup = BuildZoneLookup()
        local target = lookup[member.zone]
        if target then
            SetMapZoom(target.c, target.z)
            TriggerMemberFocusZoom(member.unit)
            return
        end
    end

    -- 2. Check if already visible on the currently viewed map (including dungeon floors where curZone == 0)
    local curCont = GetCurrentMapContinent()
    local curZone = GetCurrentMapZone()
    local prevMapID = GetCurrentMapAreaID()
    local prevLevel = GetCurrentMapDungeonLevel()
    if (curZone and curZone > 0) or (prevMapID and prevMapID > 0) then
        local cx, cy = GetPlayerMapPosition(member.unit)
        if cx and cy and (cx > 0 or cy > 0) then
            TriggerMemberFocusZoom(member.unit)
            return
        end
    end

    -- 3. Scan continents (1..N) and drill into the zone via ProcessMapClick
    local numContinents = select("#", GetMapContinents())
    for c = 1, numContinents do
        SetMapZoom(c)
        local x, y = GetPlayerMapPosition(member.unit)
        if x and y and (x > 0 or y > 0) then
            ProcessMapClick(x, y)
            TriggerMemberFocusZoom(member.unit)
            return
        end
    end

    -- 4. Not on any outdoor continent map (e.g. inside an instance) — restore exact previous map & floor
    if prevMapID and prevMapID > 0 and (not curZone or curZone == 0) then
        SetMapByID(prevMapID - 1)
        if prevLevel and prevLevel > 0 then
            SetDungeonMapLevel(prevLevel)
        end
    elseif curCont and curCont >= 0 then
        if curZone and curZone > 0 then
            SetMapZoom(curCont, curZone)
        else
            SetMapZoom(curCont)
        end
    end

    local where = (member.zone and member.zone ~= "") and (" (" .. member.zone .. ")") or ""
    print("|cff00ff00[Pathfinder]|r Cannot locate " .. (member.name or "player") .. " on the world map" .. where .. ".")
end

local function CollectGroupMembers()
    local members = {}
    local numRaid = GetNumRaidMembers()
    local numParty = GetNumPartyMembers()

    if numRaid > 0 then
        for i = 1, numRaid do
            local name, _, subgroup, level, classLoc, classFile, zone, online, isDead = GetRaidRosterInfo(i)
            if name then
                local unit = "raid" .. i
                members[#members + 1] = {
                    unit = unit,
                    name = name,
                    level = (level and level > 0) and level or UnitLevel(unit),
                    classLoc = classLoc or UnitClass(unit) or "",
                    classFile = classFile or select(2, UnitClass(unit)),
                    zone = zone,
                    online = (online == 1 or online == true),
                    isDead = (isDead == 1 or isDead == true) or UnitIsDeadOrGhost(unit),
                    subgroup = subgroup,
                    isSelf = UnitIsUnit(unit, "player"),
                }
            end
        end
        return members, "Raid"
    elseif numParty > 0 then
        -- Include player first, then party1..party4
        local pClassLoc, pClassFile = UnitClass("player")
        members[#members + 1] = {
            unit = "player",
            name = UnitName("player"),
            level = UnitLevel("player"),
            classLoc = pClassLoc or "",
            classFile = pClassFile,
            zone = GetRealZoneText(),
            online = true,
            isDead = UnitIsDeadOrGhost("player"),
            isSelf = true,
        }
        for i = 1, numParty do
            local unit = "party" .. i
            local name = UnitName(unit)
            if name then
                local classLoc, classFile = UnitClass(unit)
                local online = UnitIsConnected(unit) and true or false
                local isDead = UnitIsDeadOrGhost(unit) and true or false
                members[#members + 1] = {
                    unit = unit,
                    name = name,
                    level = UnitLevel(unit),
                    classLoc = classLoc or "",
                    classFile = classFile,
                    zone = nil,
                    online = online,
                    isDead = isDead,
                    isSelf = false,
                }
            end
        end
        return members, "Party"
    end

    return members, nil
end

local function ShowMemberTooltip(btn)
    local m = btn.memberData
    if not m then return end

    -- Use GameTooltip (not WorldMapTooltip, which Blizzard's WorldMap OnUpdate hides every frame)
    local tip = GameTooltip
    tip:SetOwner(btn, "ANCHOR_TOPLEFT")
    tip:ClearLines()

    local color = (m.classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[m.classFile]) or { r = 1, g = 1, b = 1 }
    local status = ""
    if not m.online then
        status = " |cff888888(Offline)|r"
    elseif m.isDead then
        status = " |cffff4040(Dead)|r"
    elseif m.isSelf then
        status = " |cff88ff88(You)|r"
    end

    tip:AddLine((m.name or "Unknown") .. status, color.r, color.g, color.b)

    local lvlStr = (m.level and m.level > 0) and ("Level " .. m.level .. " ") or ""
    if m.classLoc and m.classLoc ~= "" then
        local groupStr = m.subgroup and ("  |cff999999(Group " .. m.subgroup .. ")|r") or ""
        tip:AddLine(lvlStr .. m.classLoc .. groupStr, 0.9, 0.9, 0.9)
    end

    local zoneText = m.zone
    if (not zoneText or zoneText == "") and m.online then
        local x, y = GetPlayerMapPosition(m.unit)
        if x and y and (x > 0 or y > 0) then
            local curCont = GetCurrentMapContinent()
            local curZone = GetCurrentMapZone()
            if curCont and curCont > 0 and curZone and curZone > 0 then
                local zones = { GetMapZones(curCont) }
                zoneText = zones[curZone]
            end
        end
    end

    if zoneText and zoneText ~= "" then
        tip:AddLine("Zone: |cffffffff" .. zoneText .. "|r", 0.75, 0.85, 1.0)
    elseif not m.online then
        tip:AddLine("Zone: |cff888888Unknown|r", 0.75, 0.85, 1.0)
    else
        tip:AddLine("Zone: |cffaaaaaaOther zone / instance|r", 0.75, 0.85, 1.0)
    end

    if m.online then
        tip:AddLine("Click to view on map", 0.0, 1.0, 0.4)
    end

    tip:SetFrameStrata("TOOLTIP")
    tip:SetFrameLevel(999)
    tip:Show()
end

local function HideMemberTooltip()
    if GameTooltip then GameTooltip:Hide() end
end

local strip = nil        -- Inline bar strip inside PathfinderMapBottomBar (Party 1-5 + Raid toggle pill)
local raidPop = nil      -- Floating Obsidian grid above bottom bar for Raids (6-40)
local raidPill = nil     -- Compact "RAID · 25" toggle pill inside bottom bar
local tagFS = nil
local raidExpanded = true
local buttons = {}

local function GetOrCreateButton(index)
    local btn = buttons[index]
    if btn then return btn end

    btn = CreateFrame("Button", nil, strip)
    btn:SetSize(PIP_SIZE, PIP_SIZE)
    btn:EnableMouse(true)
    btn:RegisterForClicks("LeftButtonUp")
    btn:SetFrameStrata("FULLSCREEN_DIALOG")

    -- Crisp beveled Obsidian class gem pip
    local tex = btn:CreateTexture(nil, "ARTWORK")
    tex:SetAllPoints()
    tex:SetTexture(PIP_TEXTURE)
    btn.tex = tex

    -- Subtle soft outer highlight ring on hover
    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetPoint("TOPLEFT", -2, 2)
    hl:SetPoint("BOTTOMRIGHT", 2, -2)
    hl:SetTexture(PIP_TEXTURE)
    hl:SetBlendMode("ADD")
    hl:SetVertexColor(1, 1, 1, 0.40)

    -- Tiny white corner dot marking yourself
    local selfRing = btn:CreateTexture(nil, "OVERLAY")
    selfRing:SetSize(4, 4)
    selfRing:SetPoint("CENTER", 0, 0)
    selfRing:SetTexture(PIP_TEXTURE)
    selfRing:SetVertexColor(1, 1, 1, 0.95)
    selfRing:Hide()
    btn.selfRing = selfRing

    btn:SetScript("OnEnter", ShowMemberTooltip)
    btn:SetScript("OnLeave", HideMemberTooltip)
    btn:SetScript("OnClick", function(self)
        FocusMemberOnMap(self.memberData)
    end)

    buttons[index] = btn
    return btn
end

local function UpdateGroupBox()
    if not strip then return end
    if not WorldMapFrame or not WorldMapFrame:IsShown() then
        strip:Hide()
        if raidPop then raidPop:Hide() end
        return
    end

    -- Re-anchor into PathfinderMapBottomBar once Leatrix finishes initializing it
    local botBar = _G.PathfinderMapBottomBar
    if botBar and strip:GetParent() ~= botBar then
        strip:SetParent(botBar)
        strip:ClearAllPoints()
        strip:SetPoint("LEFT", botBar, "LEFT", 10, 0)
        strip:SetFrameStrata("FULLSCREEN_DIALOG")
        strip:SetFrameLevel(botBar:GetFrameLevel() + 6)
        if raidPop then
            raidPop:SetParent(botBar)
            raidPop:ClearAllPoints()
            raidPop:SetPoint("BOTTOMLEFT", botBar, "TOPLEFT", 6, 4)
            raidPop:SetFrameStrata("FULLSCREEN_DIALOG")
            raidPop:SetFrameLevel(botBar:GetFrameLevel() + 25)
        end
    end

    local members, groupType = CollectGroupMembers()
    local count = #members

    if count == 0 then
        strip:Hide()
        if raidPop then raidPop:Hide() end
        return
    end

    local baseLevel = (botBar and botBar:GetFrameLevel() or 120) + 6
    strip:SetFrameStrata("FULLSCREEN_DIALOG")
    strip:SetFrameLevel(baseLevel)

    if count <= 5 then
        -- Inline sleek party strip right inside PathfinderMapBottomBar (zero map overlap!)
        if raidPill then raidPill:Hide() end
        if raidPop then raidPop:Hide() end
        if tagFS then
            tagFS:SetText("PARTY")
            tagFS:Show()
        end

        local startX = 44
        for i = 1, count do
            local m = members[i]
            local btn = GetOrCreateButton(i)
            btn.memberData = m
            btn:SetParent(strip)
            btn:SetFrameStrata("FULLSCREEN_DIALOG")
            btn:SetFrameLevel(baseLevel + 2)
            btn:ClearAllPoints()
            btn:SetPoint("LEFT", strip, "LEFT", startX + (i - 1) * (PIP_SIZE + PIP_GAP), 0)

            local color = (m.classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[m.classFile]) or { r = 0.8, g = 0.8, b = 0.8 }
            local alpha = (m.online and not m.isDead) and 1.0 or 0.35
            btn.tex:SetVertexColor(color.r, color.g, color.b, alpha)
            if btn.selfRing then
                if m.isSelf then btn.selfRing:Show() else btn.selfRing:Hide() end
            end
            btn:Show()
        end
        strip:SetSize(startX + count * (PIP_SIZE + PIP_GAP) + 6, 24)
        strip:Show()
    else
        -- Raid mode (6-40): compact inline RAID pill + clean floating 10-col Obsidian popover above bar
        if tagFS then tagFS:Hide() end
        if raidPill then
            raidPill._fs:SetText("RAID · " .. count)
            raidPill:Show()
        end
        strip:SetSize(84, 24)
        strip:Show()

        local cols = count < MAX_COLS_RAID and count or MAX_COLS_RAID
        local rows = math.ceil(count / MAX_COLS_RAID)
        local popLevel = (botBar and botBar:GetFrameLevel() or 120) + 25
        raidPop:SetFrameStrata("FULLSCREEN_DIALOG")
        raidPop:SetFrameLevel(popLevel)

        for i = 1, count do
            local m = members[i]
            local btn = GetOrCreateButton(i)
            btn.memberData = m
            btn:SetParent(raidPop)
            btn:SetFrameStrata("FULLSCREEN_DIALOG")
            btn:SetFrameLevel(popLevel + 2)

            local col = (i - 1) % MAX_COLS_RAID
            local row = math.floor((i - 1) / MAX_COLS_RAID)
            btn:ClearAllPoints()
            btn:SetPoint("TOPLEFT", raidPop, "TOPLEFT",
                POP_PAD + col * (PIP_SIZE + PIP_GAP),
                -(POP_PAD + row * (PIP_SIZE + PIP_GAP)))

            local color = (m.classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[m.classFile]) or { r = 0.8, g = 0.8, b = 0.8 }
            local alpha = (m.online and not m.isDead) and 1.0 or 0.35
            btn.tex:SetVertexColor(color.r, color.g, color.b, alpha)
            if btn.selfRing then
                if m.isSelf then btn.selfRing:Show() else btn.selfRing:Hide() end
            end
            btn:Show()
        end

        raidPop:SetSize(
            POP_PAD * 2 + cols * PIP_SIZE + (cols - 1) * PIP_GAP,
            POP_PAD * 2 + rows * PIP_SIZE + (rows - 1) * PIP_GAP
        )
        if raidExpanded then
            raidPop:Show()
        else
            raidPop:Hide()
        end
    end

    for i = count + 1, #buttons do
        buttons[i].memberData = nil
        buttons[i]:Hide()
    end
end

local function InitGroupBox()
    if strip then return end
    local host = _G.PathfinderMapBottomBar or WorldMapScrollFrame or WorldMapFrame
    if not host then return end

    strip = CreateFrame("Frame", "PathfinderGroupBox", host)
    strip:SetSize(160, 24)
    strip:SetFrameStrata("FULLSCREEN_DIALOG")
    strip:SetFrameLevel((host:GetFrameLevel() or 10) + 6)
    if _G.PathfinderMapBottomBar then
        strip:SetPoint("LEFT", host, "LEFT", 10, 0)
    else
        strip:SetPoint("BOTTOMLEFT", host, "BOTTOMLEFT", 6, 4)
    end
    strip:Hide()

    tagFS = strip:CreateFontString(nil, "OVERLAY")
    tagFS:SetFont(GetHUDFont(), 10.5, "")
    tagFS:SetShadowOffset(1, -1)
    tagFS:SetShadowColor(0, 0, 0, 0.85)
    tagFS:SetPoint("LEFT", strip, "LEFT", 0, 0)
    tagFS:SetTextColor(0.46, 0.51, 0.60)
    tagFS:SetText("PARTY")

    raidPill = CreateFrame("Button", nil, strip)
    raidPill:SetSize(78, 20)
    raidPill:SetPoint("LEFT", strip, "LEFT", 0, 0)
    raidPill:SetBackdrop({
        bgFile = WHITE_TEX, edgeFile = WHITE_TEX, tile = false, edgeSize = 1,
        insets = { left = 0, right = 0, top = 0, bottom = 0 },
    })
    raidPill:SetBackdropColor(1, 1, 1, 0.05)
    raidPill:SetBackdropBorderColor(0.20, 0.22, 0.28, 0.9)
    local rfs = raidPill:CreateFontString(nil, "OVERLAY")
    rfs:SetFont(GetHUDFont(), 11, "")
    rfs:SetShadowOffset(1, -1)
    rfs:SetPoint("CENTER", 0, 0)
    rfs:SetTextColor(0.86, 0.90, 0.96)
    raidPill._fs = rfs
    raidPill:SetScript("OnClick", function()
        raidExpanded = not raidExpanded
        UpdateGroupBox()
    end)
    raidPill:SetScript("OnEnter", function(self) self:SetBackdropColor(1, 1, 1, 0.12) end)
    raidPill:SetScript("OnLeave", function(self) self:SetBackdropColor(1, 1, 1, 0.05) end)
    raidPill:Hide()

    raidPop = CreateFrame("Frame", "PathfinderRaidPopover", host)
    raidPop:SetFrameStrata("FULLSCREEN_DIALOG")
    raidPop:SetFrameLevel((host:GetFrameLevel() or 10) + 25)
    raidPop:SetPoint("BOTTOMLEFT", host, "TOPLEFT", 6, 4)
    raidPop:EnableMouse(true)
    raidPop:SetBackdrop({
        bgFile = WHITE_TEX, edgeFile = WHITE_TEX, tile = false, edgeSize = 1,
        insets = { left = 0, right = 0, top = 0, bottom = 0 },
    })
    raidPop:SetBackdropColor(0.042, 0.046, 0.062, 0.96)
    raidPop:SetBackdropBorderColor(0.18, 0.20, 0.26, 1)
    raidPop:Hide()

    -- WotLK 3.3.5a lacks UNIT_CONNECTION; poll 5-man party connection changes every 2s only while visible
    local connPollElapsed = 0
    local lastPartyConnMask = -1
    strip:SetScript("OnUpdate", function(_, elapsed)
        connPollElapsed = connPollElapsed + elapsed
        if connPollElapsed < 2.0 then return end
        connPollElapsed = 0
        if GetNumRaidMembers() == 0 and GetNumPartyMembers() > 0 then
            local mask = 0
            for i = 1, GetNumPartyMembers() do
                if UnitIsConnected("party" .. i) then
                    mask = mask + (2 ^ i)
                end
            end
            if mask ~= lastPartyConnMask then
                lastPartyConnMask = mask
                UpdateGroupBox()
            end
        end
    end)

    if WorldMapFrame then
        WorldMapFrame:HookScript("OnShow", UpdateGroupBox)
        WorldMapFrame:HookScript("OnHide", function()
            if strip then strip:Hide() end
            if raidPop then raidPop:Hide() end
            HideMemberTooltip()
        end)
    end
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("PARTY_MEMBERS_CHANGED")
eventFrame:RegisterEvent("RAID_ROSTER_UPDATE")
eventFrame:RegisterEvent("UNIT_FLAGS")
eventFrame:SetScript("OnEvent", function(self, event, arg1)
    if event == "PLAYER_ENTERING_WORLD" then
        InitGroupBox()
    elseif event == "UNIT_FLAGS" then
        if not arg1 or (arg1 ~= "player" and not arg1:find("^party%d") and not arg1:find("^raid%d")) then
            return
        end
    end
    if strip and WorldMapFrame and WorldMapFrame:IsShown() then
        UpdateGroupBox()
    end
end)
