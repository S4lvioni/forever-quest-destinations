local failures = 0
local function equal(actual, expected, label)
    if actual ~= expected then
        failures = failures + 1
        io.stderr:write(label .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual) .. "\n")
    end
end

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
WorldMapFrame = {shown=true, mapID=101}
function WorldMapFrame:IsShown() return self.shown end
function WorldMapFrame:GetMapID() return self.mapID end
function WorldMapFrame:GetCanvas() return canvas end
function WorldMapFrame:GetCanvasScale() return 1 end
local clock = 10
function GetTime() return clock end

local FQD = {
    Database={
        GetWorldCoordinates=function(_, x, y) return x, y, 1 end,
        GetMapCoordinates=function(_, x, y) return x, y end,
    },
    Navigation={UiMapForArea=function(_, areaID) return areaID + 100 end},
}

assert(loadfile("ForeverQuestDestinations/ObjectiveAreaService.lua"))("ForeverQuestDestinations", FQD)
assert(loadfile("ForeverQuestDestinations/ObjectiveAreaOverlay.lua"))("ForeverQuestDestinations", FQD)
assert(loadfile("ForeverQuestDestinations/MapHighlight.lua"))("ForeverQuestDestinations", FQD)

equal(FQD.MapHighlight:Select({{areaID=1, x=25, y=30}}, 101), true, "highlight selection accepted")
FQD.MapHighlight.watcher.scripts.OnUpdate(nil, .1)
equal(#FQD.MapHighlight.active, 28, "one visible circle is built from isolated pooled segments")
equal(FQD.MapHighlight.active[1].parent, canvas, "ring is parented only to the map canvas")
equal(FQD.MapHighlight.active[1]:GetFrameLevel(), 2014, "overlay is above map content and below Questie pins")
equal(FQD.MapHighlight.active[1].data, nil, "ring carries no Questie icon metadata")
equal(FQD.MapHighlight.active[1].scripts.OnEnter, nil, "ring has no mouse enter callback")
equal(FQD.MapHighlight.active[1].scripts.OnLeave, nil, "ring has no mouse leave callback")
equal(FQD.MapHighlight.active[1].scripts.OnClick, nil, "ring has no click callback")

FQD.Database.GetWorldCoordinates = function() return nil end
equal(FQD.MapHighlight:Select({{areaID=1, x=26, y=31}}, 101), true,
    "same-map coordinates do not depend on a world-coordinate round trip")
FQD.MapHighlight.watcher.scripts.OnUpdate(nil, .1)
equal(#FQD.MapHighlight.active, 28, "direct same-map coordinates render")
FQD.Database.GetWorldCoordinates = function(_, x, y) return x, y, 1 end

local first = FQD.MapHighlight.active[1]
FQD.MapHighlight:Select({{areaID=1, x=40, y=45}}, 101)
FQD.MapHighlight.watcher.scripts.OnUpdate(nil, .1)
equal(#FQD.MapHighlight.active, 28, "consecutive selection replaces prior circles")
equal(FQD.MapHighlight.active[1], first, "ring frame is reused from FQD pool")

WorldMapFrame.mapID = 202
FQD.MapHighlight.watcher.scripts.OnUpdate(nil, .1)
equal(#FQD.MapHighlight.active, 0, "manual region change clears highlight")
equal(FQD.MapHighlight.watcher.scripts.OnUpdate, nil, "watcher stops after region change")

WorldMapFrame.mapID = 101
FQD.MapHighlight:Select({{areaID=1, x=50, y=55}}, 101)
FQD.MapHighlight.watcher.scripts.OnUpdate(nil, .1)
WorldMapFrame.shown = false
FQD.MapHighlight.watcher.scripts.OnUpdate(nil, .1)
equal(#FQD.MapHighlight.active, 0, "closing map clears highlight")
equal(FQD.MapHighlight.watcher.scripts.OnUpdate, nil, "watcher stops after map closes")

WorldMapFrame.shown = false
equal(FQD.MapHighlight:Select({{areaID=1, x=60, y=65}}, 101), true, "pending map selection accepted")
clock = clock + 2
FQD.MapHighlight.watcher.scripts.OnUpdate(nil, .1)
equal(#FQD.MapHighlight.active, 0, "selection expires when map never opens")
equal(FQD.MapHighlight.watcher.scripts.OnUpdate, nil, "expired selection leaves no per-frame work")

local denseGeometry = {shapes={{kind="area", spans={}, polygon={
    {x=0, y=0}, {x=1, y=0}, {x=1, y=1}, {x=0, y=1},
}}}}
local denseOK = pcall(FQD.ObjectiveAreaOverlay.Render, FQD.ObjectiveAreaOverlay,
    canvas, denseGeometry, {}, 1000, 800, 1)
equal(denseOK, true, "contour pool exhaustion stops safely instead of positioning a nil frame")
equal(#FQD.ObjectiveAreaOverlay:ActiveFrames(), 640, "dense contour remains bounded by its pool")

if failures > 0 then os.exit(1) end
print("isolated map highlight lifecycle tests: OK")
