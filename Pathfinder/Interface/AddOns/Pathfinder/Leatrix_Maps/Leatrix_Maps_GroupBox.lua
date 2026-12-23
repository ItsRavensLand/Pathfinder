----------------------------------------------------------------------
-- Pathfinder: World Map Party / Raid Corner Box (WotLK 3.3.5a)
-- Shows a compact box in the bottom-left corner of the World Map with
-- class-colored circles for every party/raid member.
--   • Hover a circle -> tooltip with name, level, class, zone, status
--   • Click a circle -> switches the World Map to that member's zone
----------------------------------------------------------------------

local ADDON_NAME = ...
local ICON_TEXTURE = "Interface\\AddOns\\" .. (ADDON_NAME or "Pathfinder") .. "\\Leatrix_Maps\\Leatrix_Maps_Icon"

local MAX_COLS = 5
local ICON_SIZE = 20
local ICON_GAP = 1
local PAD = 3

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

local box = nil
local buttons = {}

local function GetOrCreateButton(index)
    local btn = buttons[index]
    if btn then return btn end

    btn = CreateFrame("Button", nil, box)
    btn:SetSize(ICON_SIZE, ICON_SIZE)
    btn:EnableMouse(true)
    btn:RegisterForClicks("LeftButtonUp")
    btn:SetFrameStrata("FULLSCREEN_DIALOG")
    btn:SetFrameLevel(box:GetFrameLevel() + 2)

    -- Pure Leatrix Maps class-colored circle icon (exact same texture as map teammate dots)
    local tex = btn:CreateTexture(nil, "ARTWORK")
    tex:SetAllPoints()
    tex:SetTexture(ICON_TEXTURE)
    btn.tex = tex

    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetPoint("TOPLEFT", -2, 2)
    hl:SetPoint("BOTTOMRIGHT", 2, -2)
    hl:SetTexture(ICON_TEXTURE)
    hl:SetBlendMode("ADD")
    hl:SetVertexColor(1, 1, 1, 0.45)

    btn:SetScript("OnEnter", ShowMemberTooltip)
    btn:SetScript("OnLeave", HideMemberTooltip)
    btn:SetScript("OnClick", function(self)
        FocusMemberOnMap(self.memberData)
    end)

    buttons[index] = btn
    return btn
end

local function UpdateGroupBox()
    if not box then return end
    if not WorldMapFrame or not WorldMapFrame:IsShown() then
        box:Hide()
        return
    end

    local members, groupType = CollectGroupMembers()
    local count = #members

    if count == 0 then
        box:Hide()
        return
    end

    local cols = count < MAX_COLS and count or MAX_COLS
    local rows = math.ceil(count / MAX_COLS)

    for i = 1, count do
        local m = members[i]
        local btn = GetOrCreateButton(i)
        btn.memberData = m

        local col = (i - 1) % MAX_COLS
        local row = math.floor((i - 1) / MAX_COLS)

        btn:ClearAllPoints()
        btn:SetPoint("TOPLEFT", box, "TOPLEFT",
            PAD + col * (ICON_SIZE + ICON_GAP),
            -(PAD + row * (ICON_SIZE + ICON_GAP)))

        local color = (m.classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[m.classFile]) or { r = 0.8, g = 0.8, b = 0.8 }
        local alpha = (m.online and not m.isDead) and 1.0 or 0.35
        btn.tex:SetVertexColor(color.r, color.g, color.b, alpha)
        btn:Show()
    end

    for i = count + 1, #buttons do
        buttons[i].memberData = nil
        buttons[i]:Hide()
    end

    local width = PAD * 2 + cols * ICON_SIZE + (cols - 1) * ICON_GAP
    local height = PAD * 2 + rows * ICON_SIZE + (rows - 1) * ICON_GAP
    box:SetSize(width, height)

    -- Keep box and buttons lifted above WorldMapButton (which eats mouse events)
    local baseLevel = math.max(
        (WorldMapButton and WorldMapButton:GetFrameLevel() or 0),
        (WorldMapFrame and WorldMapFrame:GetFrameLevel() or 0),
        (WorldMapScrollFrame and WorldMapScrollFrame:GetFrameLevel() or 0)
    ) + 100
    box:SetFrameStrata("FULLSCREEN_DIALOG")
    box:SetFrameLevel(baseLevel)
    for i = 1, count do
        if buttons[i] then
            buttons[i]:SetFrameStrata("FULLSCREEN_DIALOG")
            buttons[i]:SetFrameLevel(baseLevel + 2)
        end
    end
    box:Show()
end

local function InitGroupBox()
    if box then return end
    local parent = WorldMapFrame or WorldMapScrollFrame
    if not parent then return end
    local anchor = WorldMapScrollFrame or WorldMapFrame

    box = CreateFrame("Frame", "PathfinderGroupBox", parent)
    box:SetFrameStrata("FULLSCREEN_DIALOG")
    box:SetFrameLevel((WorldMapButton and WorldMapButton:GetFrameLevel() or 10) + 100)
    box:SetPoint("BOTTOMLEFT", anchor, "BOTTOMLEFT", 4, 4)
    box:EnableMouse(true)
    box:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        tile = false,
        edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    box:SetBackdropColor(0.06, 0.06, 0.08, 0.82)
    box:SetBackdropBorderColor(0.28, 0.28, 0.34, 0.9)

    box:Hide()

    -- WotLK 3.3.5a lacks UNIT_CONNECTION; poll 5-man party connection changes every 2s only while box is visible
    local connPollElapsed = 0
    local lastPartyConnMask = -1
    box:SetScript("OnUpdate", function(_, elapsed)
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
            if box then box:Hide() end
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
    if box and WorldMapFrame and WorldMapFrame:IsShown() then
        UpdateGroupBox()
    end
end)
