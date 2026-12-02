local _, FQD = ...
local Debug = {session={}}
FQD.Debug = Debug

local MAX_ENTRIES = 60

local function now()
    if date then return date("%H:%M:%S") end
    return tostring(GetTime and math.floor(GetTime()) or 0)
end

local function describe(value)
    if value == nil then return "nil" end
    local text = tostring(value)
    if #text > 500 then text = text:sub(1, 500) .. "..." end
    return text
end

function Debug:Initialize()
    local db = ForeverQuestDestinationsDB
    db.debug = db.debug == true
    db.debugLog = type(db.debugLog) == "table" and db.debugLog or {}
    self:Trace("debug", "session started")
end

function Debug:Trace(stage, detail, force)
    local entry = string.format("[%s] %s: %s", now(), tostring(stage), describe(detail))
    self.lastStage, self.lastEntry = stage, entry
    self.session[#self.session + 1] = entry
    if #self.session > MAX_ENTRIES then table.remove(self.session, 1) end
    local db = ForeverQuestDestinationsDB
    if db then
        db.lastDebugStage, db.lastDebugEntry = stage, entry
        if db.debug or force then
            db.debugLog[#db.debugLog + 1] = entry
            if #db.debugLog > MAX_ENTRIES then table.remove(db.debugLog, 1) end
        end
        if db.debug and FQD.Print then FQD:Print(entry) end
    end
end

function Debug:Error(stage, message)
    local detail = describe(message)
    if debugstack then detail = detail .. " | " .. describe(debugstack(2, 4, 4)) end
    self:Trace("ERROR/" .. tostring(stage), detail, true)
    if FQD.Tracker and FQD.Tracker.SetStatus then
        FQD.Tracker:SetStatus("Erro em " .. tostring(stage) .. ". Use /fqd debug dump", true)
    end
end

function Debug:SetEnabled(enabled)
    ForeverQuestDestinationsDB.debug = enabled == true
    self:Trace("debug", enabled and "enabled" or "disabled", true)
end

function Debug:Dump()
    local log = #self.session > 0 and self.session or (ForeverQuestDestinationsDB.debugLog or {})
    FQD:Print("--- debug dump (" .. #log .. ") ---")
    for _, entry in ipairs(log) do FQD:Print(entry) end
    FQD:Print("--- end debug dump ---")
end

function Debug:Clear()
    self.session = {}
    ForeverQuestDestinationsDB.debugLog = {}
    ForeverQuestDestinationsDB.lastDebugStage = nil
    ForeverQuestDestinationsDB.lastDebugEntry = nil
    self:Trace("debug", "log cleared", true)
end

function Debug:Navigation(stage, fields)
    local parts = {tostring(stage)}
    local keys = {}
    for key in pairs(type(fields) == "table" and fields or {}) do keys[#keys + 1] = key end
    table.sort(keys)
    for _, key in ipairs(keys) do parts[#parts + 1] = tostring(key) .. "=" .. tostring(fields[key]) end
    local entry = table.concat(parts, "; ")
    local db = ForeverQuestDestinationsDB
    if db then
        db.navigationTrace = type(db.navigationTrace) == "table" and db.navigationTrace or {}
        db.navigationTrace[#db.navigationTrace + 1] = entry
        if #db.navigationTrace > 12 then table.remove(db.navigationTrace, 1) end
    end
    self:Trace("navigation", entry)
end

function Debug:NavigationDump()
    local trace = ForeverQuestDestinationsDB and ForeverQuestDestinationsDB.navigationTrace or {}
    FQD:Print("--- navigation (" .. tostring(#trace) .. ") ---")
    for _, entry in ipairs(trace) do FQD:Print(entry) end
end

