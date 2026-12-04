local addonName, FQD = ...

FQD.name = addonName
FQD.modules = FQD.modules or {}
FQD.UNKNOWN_KEY = "__FQD_UNKNOWN__"
FQD.SUPPLIES_KEY = "__FQD_SUPPLIES__"

local locale = GetLocale and GetLocale() or "enUS"
FQD.L = setmetatable(FQD.locales[locale] or FQD.locales.enUS, {
    __index = FQD.locales.enUS,
})

function FQD:Print(message)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cff80dfffFQD:|r " .. tostring(message))
    end
end

function FQD:ImportQuestie(name)
    if not QuestieLoader or type(QuestieLoader.ImportModule) ~= "function" then return nil end
    local ok, module = pcall(QuestieLoader.ImportModule, QuestieLoader, name)
    if ok and type(module) == "table" then return module end
end

function FQD:InitializeSettings()
    ForeverQuestDestinationsDB = type(ForeverQuestDestinationsDB) == "table" and ForeverQuestDestinationsDB or {}
    local db = ForeverQuestDestinationsDB
    db.point = db.point or "TOPRIGHT"
    db.relativePoint = db.relativePoint or "TOPRIGHT"
    db.x = tonumber(db.x) or -40
    db.y = tonumber(db.y) or -220
    db.width = tonumber(db.width) or 330
    db.maxHeight = tonumber(db.maxHeight) or tonumber(db.height) or 520
    db.maxHeight = math.max(90, db.maxHeight)
    db.height = nil
    db.scale = tonumber(db.scale) or 1
    db.backgroundOpacity = math.max(0, math.min(1, tonumber(db.backgroundOpacity) or .55))
    db.locked = db.locked ~= false
    db.shown = db.shown ~= false
    db.contentCollapsed = db.contentCollapsed == true
    db.collapsed = type(db.collapsed) == "table" and db.collapsed or {}
    local validSorts = {count_asc=true, count_desc=true, distance_asc=true, distance_desc=true, xp_asc=true, xp_desc=true}
    db.sortMode = validSorts[db.sortMode] and db.sortMode or "count_desc"
    local validFilters = {all=true, completed=true, pending=true}
    db.questFilter = validFilters[db.questFilter] and db.questFilter or "all"
    db.currentContinentOnly = db.currentContinentOnly == true
    db.showRegionXP = db.showRegionXP ~= false
    db.fontSizeOffset = math.max(0, math.min(4, math.floor(tonumber(db.fontSizeOffset) or 1)))
    -- A common commodity must be available from vendors in more than one real zone.
    db.commercialMinVendorRegions = math.max(2, tonumber(db.commercialMinVendorRegions) or 2)
end

function FQD:IsSecret(value)
    return type(issecretvalue) == "function" and issecretvalue(value)
end

