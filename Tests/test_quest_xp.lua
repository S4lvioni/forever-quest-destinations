local function equal(actual, expected, label)
    assert(actual == expected, label .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

local playerLevel, haveData, nativeXP, now = 30, false, 0, 100
local requests = 0
function UnitLevel() return playerLevel end
function GetTime() return now end
function GetQuestLogRewardXP() return nativeXP end
C_QuestLog = {
    HaveQuestData=function() return haveData end,
    RequestLoadQuestByID=function() requests = requests + 1 end,
}

local FQD = {IsSecret=function() return false end}
assert(loadfile("ForeverQuestDestinations/Database.lua"))("ForeverQuestDestinations", FQD)
local db = FQD.Database
db.questXP = {
    db={[2]={30, 900}},
    GetQuestLogRewardXP=function(_, questID) return questID == 2 and 750 or 0 end,
}

local result = db:GetQuestRewardXP(1)
equal(result.status, "pending", "cold quest data remains pending")
equal(result.amount, nil, "pending data is not zero")
equal(requests, 1, "cold data is requested")
db:GetQuestRewardXP(1)
equal(requests, 1, "load request is throttled")

haveData, nativeXP = true, 1234
db:InvalidateQuestRewardXP(1)
result = db:GetQuestRewardXP(1)
equal(result.status, "known", "loaded native XP is known")
equal(result.amount, 1234, "native XP amount")
equal(result.source, "client", "native XP source")
equal(result.estimated, false, "native XP is not marked estimated")

nativeXP = 0
db:InvalidateQuestRewardXP(1)
result = db:GetQuestRewardXP(1)
equal(result.status, "known", "loaded zero XP is known")
equal(result.amount, 0, "loaded zero is preserved")

C_QuestLog.HaveQuestData = nil
db:InvalidateQuestRewardXP(2)
result = db:GetQuestRewardXP(2)
equal(result.status, "known", "Questie fallback is known when its base row exists")
equal(result.amount, 750, "Questie fallback amount")
equal(result.estimated, true, "Questie fallback is estimated")

db:InvalidateQuestRewardXP(3)
result = db:GetQuestRewardXP(3)
equal(result.status, "unknown", "missing native and Questie data stays unknown")
equal(result.amount, nil, "unknown XP is not converted to zero")

playerLevel = 31
db:InvalidateQuestRewardXP()
equal(db:GetQuestRewardXP(2).playerLevel, 31, "level-sensitive cache is rebuilt")

print("quest XP adapter tests: OK")
