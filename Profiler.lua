local _, FQD = ...
local Profiler = {enabled=false, current={}, last={}, counts={}}
FQD.Profiler = Profiler

function Profiler:Now()
    if type(debugprofilestop) == "function" then return debugprofilestop() end
    if type(GetTimePreciseSec) == "function" then return GetTimePreciseSec() * 1000 end
    return (GetTime and GetTime() or 0) * 1000
end

function Profiler:SetEnabled(enabled)
    self.enabled = enabled == true
    ForeverQuestDestinationsDB.profileEnabled = self.enabled
    if self.enabled then self:Reset() end
    FQD:Print("Profiling: " .. (self.enabled and "ON" or "OFF"))
end

function Profiler:Reset()
    self.current, self.last, self.counts = {}, {}, {}
end

function Profiler:Begin(label)
    if self.enabled then self.current[label] = self:Now() end
end

function Profiler:Finish(label)
    if not self.enabled then return 0 end
    local started = self.current[label]
    if not started then return 0 end
    self.current[label] = nil
    return self:Record(label, self:Now() - started)
end

function Profiler:Record(label, milliseconds)
    if not self.enabled then return milliseconds end
    self.last[label] = milliseconds
    self.counts[label] = (self.counts[label] or 0) + 1
    return milliseconds
end

function Profiler:Report()
    local labels = {}
    for label in pairs(self.last) do labels[#labels + 1] = label end
    table.sort(labels)
    FQD:Print("--- profile (ms; última medição) ---")
    if #labels == 0 then FQD:Print("Sem amostras. Use /fqd profile on e interaja com o rastreador.") end
    for _, label in ipairs(labels) do
        FQD:Print(string.format("%s: %.3f (%d amostras)", label, self.last[label], self.counts[label] or 1))
    end
end
