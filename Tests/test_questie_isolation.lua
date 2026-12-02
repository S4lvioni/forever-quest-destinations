local function forbidden(name)
    return function() error("forbidden external map contract touched: " .. name, 2) end
end

HBDPins = setmetatable({}, {__index=function(_, key) return forbidden("HBDPins." .. tostring(key)) end})
hooksecurefunc = forbidden("hooksecurefunc")

local function noop() end
local function newFrame()
    local frame = {shown=true, scripts={}, level=1, width=1000, height=800}
    frame.SetSize = function(self, width, height) self.width, self.height = width, height end
    frame.GetSize = function(self) return self.width, self.height end
    frame.GetWidth, frame.GetHeight = function(self) return self.width end, function(self) return self.height end
    frame.EnableMouse, frame.ClearAllPoints, frame.SetPoint, frame.SetScale = noop, noop, noop, noop
    frame.SetParent = function(self, parent) self.parent = parent end
    frame.SetFrameLevel = function(self, level) self.level = level end
    frame.GetFrameLevel = function(self) return self.level end
    frame.SetScript = function(self, name, callback) self.scripts[name] = callback end
    frame.Hide = function(self) self.shown = false end
    frame.Show = function(self) self.shown = true end
    frame.CreateTexture = function()
        return {SetAllPoints=noop, SetTexture=noop, SetBlendMode=noop, SetVertexColor=noop, SetAlpha=noop, SetColorTexture=noop}
    end
    frame.CreateFontString = function()
        return {SetPoint=noop, SetTextColor=noop, SetText=noop}
    end
    return frame
end

UIParent = newFrame()
function CreateFrame() return newFrame() end
local canvas = newFrame()
WorldMapFrame = {
    shown=true,
    mapID=101,
    pinPools=setmetatable({}, {__newindex=forbidden("WorldMapFrame.pinPools")}),
    dataProviders=setmetatable({}, {__newindex=forbidden("WorldMapFrame.dataProviders")}),
    AddDataProvider=forbidden("WorldMapFrame:AddDataProvider"),
    AcquirePin=forbidden("WorldMapFrame:AcquirePin"),
}
function WorldMapFrame:IsShown() return self.shown end
function WorldMapFrame:GetMapID() return self.mapID end
function WorldMapFrame:GetCanvas() return canvas end
function WorldMapFrame:GetCanvasScale() return 1 end
function GetTime() return 10 end

local adapterCalls = 0
local FQD = {
    Database={
        GetWorldCoordinates=function(_, x, y) adapterCalls = adapterCalls + 1; return x, y, 1 end,
        GetMapCoordinates=function(_, x, y) adapterCalls = adapterCalls + 1; return x, y end,
    },
    Navigation={UiMapForArea=function(_, areaID) return areaID + 100 end},
}

assert(loadfile("ForeverQuestDestinations/ObjectiveAreaService.lua"))("ForeverQuestDestinations", FQD)
assert(loadfile("ForeverQuestDestinations/ObjectiveAreaOverlay.lua"))("ForeverQuestDestinations", FQD)
assert(loadfile("ForeverQuestDestinations/MapHighlight.lua"))("ForeverQuestDestinations", FQD)
assert(FQD.MapHighlight:Select({{areaID=1, x=25, y=30}}, 101), "selection should be accepted")
FQD.MapHighlight.watcher.scripts.OnUpdate(nil, .1)

assert(adapterCalls == 0, "same-map overlay must not touch external coordinate state")
assert(#FQD.MapHighlight.active == 28, "one FQD-owned circle should use its pooled segments")
assert(FQD.MapHighlight.active[1].parent == canvas, "circle should be a plain canvas child")
assert(FQD.MapHighlight.active[1].data == nil, "circle must not impersonate Questie iconData")
assert(FQD.ObjectiveAreaOverlay.label == nil, "map identification label must not be created")
assert(next(WorldMapFrame.pinPools) == nil, "FQD must not register map pin pools")
assert(next(WorldMapFrame.dataProviders) == nil, "FQD must not register map data providers")

print("Questie isolation contract tests: OK")
