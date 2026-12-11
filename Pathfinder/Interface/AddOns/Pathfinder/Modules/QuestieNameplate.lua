---@class QuestieNameplate
local QuestieNameplate = QuestieLoader:CreateModule("QuestieNameplate")
local _QuestieNameplate = QuestieNameplate.private
-------------------------
--Import modules.
-------------------------
---@type QuestieTooltips
local QuestieTooltips = QuestieLoader:ImportModule("QuestieTooltips")

--- COMPATIBILITY ---
local UnitGUID = QuestieCompat.UnitGUID

local activeGUIDs = {}
local npFrames = {}
local npUnusedFrames = {}
local npFramesCount = 0

local activeTargetFrame


-- Not used
function QuestieNameplate:Initialize()
    -- Nothing to initialize
end

---@param token string
function QuestieNameplate:NameplateCreated(token)
    Questie:Debug(Questie.DEBUG_SPAM, "[QuestieNameplate:NameplateCreated]")
    -- if nameplates are disabled, don't create new nameplates.
    if (not Questie.db.profile.nameplateEnabled) then
        return
    end

    -- to avoid memory issues
    if npFramesCount >= 300 then
        return
    end

    local unitGUID = UnitGUID(token)
    local unitName, _ = UnitName(token)

    if (not unitGUID) or (not unitName) then
        return
    end

    local unitType, _, _, _, _, npcId, _ = strsplit("-", unitGUID)
    if unitType ~= "Creature" and unitType ~= "Vehicle" then
        -- We only draw name plates on NPCs/creatures and Vehicles (oddness with Chillmaw being a Vehicle?!?!) and skip players, pets, etc
        return
    end

    local icon, questText = _QuestieNameplate.GetValidIcon(QuestieTooltips.lookupByKey["m_" .. npcId])

    if icon then
        activeGUIDs[unitGUID] = token

        local f = _QuestieNameplate.GetFrame(unitGUID)
        f.lastIcon = icon
        if questText and questText ~= "" then
            f.lastText = questText
        end
        _QuestieNameplate.UpdateFrameLayout(f, icon, f.lastText)
        f:Show()
    end
end

---@param token string
function QuestieNameplate:NameplateDestroyed(token)
    Questie:Debug(Questie.DEBUG_SPAM, "[QuestieNameplate:NameplateDestroyed]")

    if (not Questie.db.profile.nameplateEnabled) then
        return
    end

    local unitGUID = UnitGUID(token)

    if unitGUID and activeGUIDs[unitGUID] then
        activeGUIDs[unitGUID] = nil
        _QuestieNameplate.RemoveFrame(unitGUID)
    end
end

function QuestieNameplate:UpdateNameplate()
    Questie:Debug(Questie.DEBUG_SPAM, "[QuestieNameplate:UpdateNameplate]")

    for guid, token in pairs(activeGUIDs) do

        local unitName, _ = UnitName(token)
        local _, _, _, _, _, npcId, _ = strsplit("-", guid)

        if (not unitName) or (not npcId) then
            return
        end

        local icon, questText = _QuestieNameplate.GetValidIcon(QuestieTooltips.lookupByKey["m_" .. npcId])

        if icon then
            local frame = _QuestieNameplate.GetFrame(guid)
            local newText = (questText and questText ~= "") and questText or frame.lastText
            if frame.lastIcon ~= icon or frame.lastText ~= newText then
                frame.lastIcon = icon
                frame.lastText = newText
                _QuestieNameplate.UpdateFrameLayout(frame, icon, newText)
            end
            frame:Show()
        else
            -- tooltip removed but we still have the frame active, remove it
            activeGUIDs[guid] = nil
            _QuestieNameplate.RemoveFrame(guid)
        end
    end
end

function QuestieNameplate:RedrawIcons()
    for _, frame in pairs(npFrames) do
        local parent = frame:GetParent()
        local anchorFrame = (parent and parent.UnitFrame) or parent

        frame:ClearAllPoints()
        frame:SetPoint("BOTTOM", anchorFrame, "TOP", Questie.db.profile.nameplateX or 0, (Questie.db.profile.nameplateY or 0) + 14)
        if frame.lastIcon then
            _QuestieNameplate.UpdateFrameLayout(frame, frame.lastIcon, frame.lastText)
        end
    end
end

function QuestieNameplate:HideCurrentFrames()
    for guid, _ in pairs(activeGUIDs) do
        activeGUIDs[guid] = nil
        _QuestieNameplate.RemoveFrame(guid)
    end
end

function QuestieNameplate:DrawTargetFrame()
    Questie:Debug(Questie.DEBUG_SPAM, "[QuestieNameplate:DrawTargetFrame]")

    if (not Questie.db.profile.nameplateTargetFrameEnabled) then
        return
    end

    -- always remove the previous frame if it exists
    if activeTargetFrame ~= nil then
        activeTargetFrame.Icon:SetTexture(nil)
        activeTargetFrame:Hide()
    end

    local unitGUID = UnitGUID("target")
    local unitName = UnitName("target")

    if (not unitName) or (not unitGUID) then
        -- We need the GUID and name, this should not happen
        return
    end

    local unitType, _, _, _, _, npcId, _ = strsplit("-", unitGUID)
    if unitType ~= "Creature" and unitType ~= "Vehicle" then
        -- We only draw name plates on NPCs/creatures and Vehicles (oddness with Chillmaw being a Vehicle?!?!) and skip players, pets, etc
        return
    end

    local icon = _QuestieNameplate.GetValidIcon(QuestieTooltips.lookupByKey["m_" .. npcId])
    if (not icon) then
        return
    end

    if not activeTargetFrame then
        activeTargetFrame = _QuestieNameplate.GetTargetFrameIconFrame()
    end

    activeTargetFrame.Icon:SetTexture(icon)
    activeTargetFrame:Show()
end

function QuestieNameplate:HideCurrentTargetFrame()
    if (not activeTargetFrame) then
        return
    end

    activeTargetFrame.Icon:SetTexture(nil)
    activeTargetFrame:Hide()
    activeTargetFrame = nil
end

function QuestieNameplate:RedrawFrameIcon()
    if (not Questie.db.profile.nameplateTargetFrameEnabled) or (not activeTargetFrame) then
        return
    end

    local iconScale = Questie.db.profile.nameplateTargetFrameScale
    activeTargetFrame:SetWidth(16 * iconScale)
    activeTargetFrame:SetHeight(16 * iconScale)
    activeTargetFrame:ClearAllPoints()
    activeTargetFrame:SetPoint("RIGHT", Questie.db.profile.nameplateTargetFrameX or 0, Questie.db.profile.nameplateTargetFrameY or 0)
end


---@param guid string
function _QuestieNameplate.GetFrame(guid)
    if npFrames[guid] then
        return npFrames[guid]
    end

    local parent
    if QuestieCompat and QuestieCompat.Is335 then
        parent = guid
    elseif C_NamePlate and C_NamePlate.GetNamePlateForUnit then
        parent = C_NamePlate.GetNamePlateForUnit(activeGUIDs[guid])
    else
        parent = guid
    end
    if not parent then return nil end

    local frame = tremove(npUnusedFrames)

    if (not frame) then
        frame = CreateFrame("Frame")
        npFramesCount = npFramesCount + 1
    end

    local iconScale = Questie.db.profile.nameplateScale or 1
    local anchorFrame = (parent and parent.UnitFrame) or parent

    local strata = "HIGH"
    if anchorFrame and anchorFrame.GetFrameStrata then
        local s = anchorFrame:GetFrameStrata()
        if s and s ~= "UNKNOWN" then
            strata = s
        end
    end
    frame:SetFrameStrata(strata)

    local level = 25
    if anchorFrame and anchorFrame.GetFrameLevel then
        level = anchorFrame:GetFrameLevel() + 10
    end
    frame:SetFrameLevel(level)

    frame:SetWidth(16 * iconScale)
    frame:SetHeight(16 * iconScale)
    frame:EnableMouse(false)
    frame:SetParent(anchorFrame)
    frame:SetScale(iconScale)
    frame:ClearAllPoints()
    frame:SetPoint("BOTTOM", anchorFrame, "TOP", Questie.db.profile.nameplateX or 0, (Questie.db.profile.nameplateY or 0) + 14)

    frame.Icon = frame.Icon or frame:CreateTexture(nil, "ARTWORK")

    if not frame.Text then
        frame.Text = frame:CreateFontString(nil, "OVERLAY")
        local font = (GameFontNormal and GameFontNormal:GetFont()) or "Fonts\\FRIZQT__.TTF"
        frame.Text:SetFont(font, 10, "OUTLINE")
        frame.Text:SetTextColor(1, 0.82, 0)
        frame.Text:SetShadowOffset(1, -1)
        frame.Text:SetJustifyH("LEFT")
        frame.Text:SetJustifyV("MIDDLE")
    end

    npFrames[guid] = frame

    return frame
end

function _QuestieNameplate.UpdateFrameLayout(frame, icon, questText)
    if not frame then return end
    local iconScale = Questie.db.profile.nameplateScale or 1
    local iconSize = 16 * iconScale

    frame.Icon:SetTexture(icon)
    frame.Icon:SetWidth(iconSize)
    frame.Icon:SetHeight(iconSize)

    -- If new questText is empty but frame already has a valid lastText, preserve it
    if (not questText or questText == "") and frame.lastText and frame.lastText ~= "" then
        questText = frame.lastText
    end

    if questText and questText ~= "" then
        frame.Text:SetText(questText)
        frame.Text:Show()
        local textWidth = frame.Text:GetStringWidth() or 0
        local textHeight = frame.Text:GetStringHeight() or 0
        local totalWidth = textWidth + 4 + iconSize

        frame:SetWidth(totalWidth)
        frame:SetHeight(math.max(16, iconSize, textHeight))

        frame.Text:ClearAllPoints()
        frame.Text:SetPoint("LEFT", frame, "LEFT", 0, 0)

        frame.Icon:ClearAllPoints()
        frame.Icon:SetPoint("LEFT", frame.Text, "RIGHT", 4, 0)
    else
        frame.Text:SetText("")
        frame.Text:Hide()
        frame:SetWidth(iconSize)
        frame:SetHeight(iconSize)

        frame.Icon:ClearAllPoints()
        frame.Icon:SetPoint("CENTER", frame, "CENTER", 0, 0)
    end
end

function _QuestieNameplate.GetTargetFrameIconFrame()
    local frame = CreateFrame("Frame")

    local iconScale = Questie.db.profile.nameplateTargetFrameScale
    local strata = "MEDIUM"

    local targetFrame = TargetFrame -- Default Blizzard target frame
    if ElvUF_Target then
        targetFrame = ElvUF_Target
        strata = "LOW"
    elseif PitBull4_Frames_Target then
        targetFrame = PitBull4_Frames_Target
    elseif AzeriteUnitFrameTarget then
        targetFrame = AzeriteUnitFrameTarget
        strata = "LOW"
    elseif GwTargetUnitFrame then
        targetFrame = GwTargetUnitFrame
        strata = "LOW"
    elseif SUFUnittarget then
        targetFrame = SUFUnittarget
        frame:SetFrameLevel(SUFUnittarget:GetFrameLevel() + 1)
    end

    frame:SetParent(targetFrame)
    frame:SetFrameStrata(strata)
    frame:SetFrameLevel(11)
    frame:SetWidth(16 * iconScale)
    frame:SetHeight(16 * iconScale)
    frame:EnableMouse(false)

    frame:ClearAllPoints()
    frame:SetPoint("RIGHT", Questie.db.profile.nameplateTargetFrameX or 0, Questie.db.profile.nameplateTargetFrameY or 0)

    frame.Icon = frame:CreateTexture(nil, "ARTWORK")
    frame.Icon:ClearAllPoints()
    frame.Icon:SetAllPoints(frame)

    return frame
end

---@param guid string
function _QuestieNameplate.RemoveFrame(guid)
    if (not npFrames[guid]) then
        return
    end

    local frame = npFrames[guid]
    table.insert(npUnusedFrames, frame)
    frame.Icon:SetTexture(nil) -- fix for overlapping icons
    frame.lastIcon = nil
    if frame.Text then
        frame.Text:SetText("")
        frame.Text:Hide()
    end
    frame.lastText = nil
    frame:Hide()
    npFrames[guid] = nil
end

local scratchEntries = {}
local scratchEntryPool = {}
local scratchSeen = {}
local scratchLines = {}
local function sortEntriesByKey(a, b)
    return a.sortKey < b.sortKey
end

---@param tooltips table<string, table>
function _QuestieNameplate.GetValidIcon(tooltips) -- collects all valid (incomplete) quest objectives for this mob
    if (not tooltips) then
        return
    end

    local firstIcon = nil
    for i = 1, #scratchEntries do
        scratchEntryPool[#scratchEntryPool + 1] = scratchEntries[i]
        scratchEntries[i] = nil
    end
    wipe(scratchSeen)
    wipe(scratchLines)

    for _, tooltip in pairs(tooltips) do
        local questId = tooltip.questId
        local obj = tooltip.objective

        if questId and QuestiePlayer and QuestiePlayer.currentQuestlog and (not QuestiePlayer.currentQuestlog[questId]) then
            -- Quest not in current quest log, skip
        else
            local qIndex = questId and QuestieCompat and QuestieCompat.GetQuestLogIndexByID and QuestieCompat.GetQuestLogIndexByID(questId)
            local questTitle = nil
            local isComplete = nil

            if qIndex then
                local title, _, _, _, _, _, isComp = GetQuestLogTitle(qIndex)
                questTitle = title
                isComplete = isComp
            end

            if not questTitle and questId and QuestieDB and QuestieDB.QueryQuestSingle then
                questTitle = QuestieDB.QueryQuestSingle(questId, "name")
            end

            local isCompleted = false
            if isComplete == 1 or isComplete == true then
                isCompleted = true
            end

            local cur, max = nil, nil
            if qIndex and obj and obj.Index and GetQuestLogLeaderBoard then
                local leaderBoardText, _, isFinished = GetQuestLogLeaderBoard(obj.Index, qIndex)
                if isFinished then
                    isCompleted = true
                elseif leaderBoardText then
                    local c, m = string.match(leaderBoardText, "(%d+)%s*/%s*(%d+)")
                    if c and m then
                        cur, max = tonumber(c), tonumber(m)
                        if cur and max and cur >= max then
                            isCompleted = true
                        end
                    end
                end
            end

            if not isCompleted and obj then
                if obj.Update then
                    obj.isUpdated = nil
                    obj:Update()
                end
                if obj.Completed then
                    isCompleted = true
                elseif obj.Needed and obj.Collected and obj.Collected >= obj.Needed then
                    isCompleted = true
                end
            end

            if (not isCompleted) and obj and obj.Icon then
                -- If the tooltip icon is Questie.ICON_TYPE_OBJECT we use Questie.ICON_TYPE_LOOT because NPCs should never show
                -- a cogwheel icon.
                local iconType = obj.Icon
                local icon = nil
                if iconType == Questie.ICON_TYPE_OBJECT or iconType == Questie.ICON_TYPE_LOOT then
                    icon = Questie.icons["loot"]
                elseif iconType == Questie.ICON_TYPE_SLAY then
                    icon = Questie.icons["slay"]
                elseif iconType == Questie.ICON_TYPE_EVENT then
                    icon = Questie.icons["event"]
                elseif iconType == Questie.ICON_TYPE_TALK then
                    icon = Questie.icons["talk"]
                elseif iconType == Questie.ICON_TYPE_AVAILABLE or iconType == Questie.ICON_TYPE_AVAILABLE_GRAY then
                    icon = Questie.icons["available"]
                elseif iconType == Questie.ICON_TYPE_REPEATABLE then
                    icon = Questie.icons["repeatable"]
                elseif iconType == Questie.ICON_TYPE_COMPLETE then
                    icon = Questie.icons["complete"]
                end

                if icon then
                    if not firstIcon then
                        firstIcon = icon
                    end

                    if not cur and obj then
                        if obj.Needed and obj.Needed > 0 then
                            cur = obj.Collected or 0
                            max = obj.Needed
                        elseif obj.numRequired and obj.numRequired > 0 then
                            cur = obj.numFulfilled or 0
                            max = obj.numRequired
                        end
                    end

                    local displayText = questTitle or ""
                    if cur and max then
                        displayText = displayText .. " (" .. cur .. "/" .. max .. ")"
                    end

                    local dedupKey = (questId or 0) * 100 + (obj.Index or 0)
                    if displayText ~= "" and not scratchSeen[dedupKey] then
                        scratchSeen[dedupKey] = true
                        local entry = table.remove(scratchEntryPool) or {}
                        entry.sortKey = dedupKey
                        entry.text = displayText
                        scratchEntries[#scratchEntries + 1] = entry
                    end
                end
            end
        end
    end

    if not firstIcon then
        return nil
    end

    if #scratchEntries > 1 then
        table.sort(scratchEntries, sortEntriesByKey)
    end

    for i = 1, #scratchEntries do
        scratchLines[i] = scratchEntries[i].text
    end

    return firstIcon, table.concat(scratchLines, "\n")
end
