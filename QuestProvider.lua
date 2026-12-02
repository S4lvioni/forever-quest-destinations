local _, FQD = ...
local QuestProvider = {groups={}, quests={}}
FQD.QuestProvider = QuestProvider

function QuestProvider:Refresh()
    local profiler = FQD.Profiler and FQD.Profiler.enabled and FQD.Profiler or nil
    local totalStart = profiler and profiler:Now() or 0
    local questieStart = profiler and profiler:Now() or 0
    local accepted = FQD.Database:GetAcceptedQuests()
    if profiler then profiler:Record("Questie query", profiler:Now() - questieStart) end
    self.groups, self.quests = FQD.Grouping:Build(accepted)
    if profiler then profiler:Record("data refresh total", profiler:Now() - totalStart) end
    return self.groups, self.quests
end

