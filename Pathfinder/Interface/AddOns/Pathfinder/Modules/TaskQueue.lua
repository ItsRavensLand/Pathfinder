---@class TaskQueue
local TaskQueue = QuestieLoader:CreateModule("TaskQueue")
local _TaskQueue = TaskQueue.private

local taskQueueEventFrame = CreateFrame("Frame", "QuestieTaskQueueEventFrame", UIParent)
taskQueueEventFrame:Hide()

_TaskQueue.queue = {}
function TaskQueue:OnUpdate()
    local val = table.remove(_TaskQueue.queue, 1)
    if val then
        val()
    end
    if #_TaskQueue.queue == 0 then
        taskQueueEventFrame:Hide()
    end
end

function TaskQueue:Queue(...)
    local n = select("#", ...)
    if n == 0 then return end
    for i = 1, n do
        local val = select(i, ...)
        if val then
            _TaskQueue.queue[#_TaskQueue.queue + 1] = val
        end
    end
    if #_TaskQueue.queue > 0 then
        taskQueueEventFrame:Show()
    end
end

taskQueueEventFrame:SetScript("OnUpdate", TaskQueue.OnUpdate)
