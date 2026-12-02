local _, FQD = ...
local MapHighlight = {active={}, points={}, projected={}}
FQD.MapHighlight = MapHighlight

local MAX_POINTS, OPEN_GRACE = 600, 1.5

local function watcher()
    if MapHighlight.watcher then return MapHighlight.watcher end
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:EnableMouse(false)
    MapHighlight.watcher = frame
    return frame
end

local function overlay()
    return FQD.ObjectiveAreaOverlay
end

function MapHighlight:Clear()
    local renderer = overlay()
    if renderer then renderer:Clear() end
    self.active, self.points, self.projected = {}, {}, {}
    self.expectedMapID, self.pendingUntil, self.layoutKey, self.metadata = nil, nil, nil, nil
    if self.watcher then self.watcher:SetScript("OnUpdate", nil) end
end

local function canvasMeasure(canvas)
    local width, height = canvas:GetSize()
    local canvasScale = 1
    if WorldMapFrame.GetCanvasScale then canvasScale = WorldMapFrame:GetCanvasScale() or 1 end
    return width, height, 1 / math.max(.01, canvasScale)
end

function MapHighlight:Project(mapID)
    local adapter = FQD.Database
    local result = {}
    for _, point in ipairs(self.points) do
        local ok, x, y
        if point.mapID == mapID then
            ok, x, y = true, point.mapX, point.mapY
        elseif point.worldX and point.worldY and point.instance then
            ok, x, y = pcall(adapter.GetMapCoordinates, adapter,
                point.worldX, point.worldY, point.instance, mapID)
        end
        if ok and type(x) == "number" and type(y) == "number"
            and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
            result[#result + 1] = {x=x, y=y}
        end
    end
    self.projected = result
    if FQD.Debug then FQD.Debug:Navigation("project", {map=mapID, input=#self.points, output=#result}) end
    return result
end

function MapHighlight:Layout(canvas, mapID, width, height, inverseScale)
    local service, renderer = FQD.ObjectiveAreaService, overlay()
    if not service or not renderer then self:Clear(); return end
    local projected = self:Project(mapID)
    if #projected == 0 then self:Clear(); return end
    local metadata = {}
    for key, value in pairs(self.metadata or {}) do metadata[key] = value end
    metadata.aspect = width / height
    local geometry = service:Build(projected, mapID, metadata)
    renderer:Render(canvas, geometry, metadata, width, height, inverseScale)
    self.active = renderer:ActiveFrames()
    if FQD.Debug then
        FQD.Debug:Navigation("render", {map=mapID, projected=#projected,
            shapes=#(geometry.shapes or {}), frames=#self.active,
            frameLevel=self.active[1] and self.active[1]:GetFrameLevel() or "none"})
    end
end

function MapHighlight:Update(elapsed)
    local map = WorldMapFrame
    local now = GetTime and GetTime() or 0
    if not map or not map:IsShown() then
        if not self.pendingUntil or now >= self.pendingUntil then self:Clear() end
        return
    end
    local mapID = map.GetMapID and map:GetMapID()
    if mapID ~= self.expectedMapID then
        if not self.pendingUntil or now >= self.pendingUntil then self:Clear() end
        return
    end
    self.pendingUntil = nil
    local canvas = map.GetCanvas and map:GetCanvas()
    if not canvas then self:Clear(); return end
    local width, height, inverseScale = canvasMeasure(canvas)
    if not width or not height or width <= 0 or height <= 0 then return end
    local layoutKey = table.concat({tostring(canvas), mapID, string.format("%.2f", width),
        string.format("%.2f", height), string.format("%.4f", inverseScale)}, ":")
    if self.layoutKey ~= layoutKey then
        self.layoutKey = layoutKey
        self:Layout(canvas, mapID, width, height, inverseScale)
    elseif overlay() then
        overlay():Pulse(elapsed)
    end
end

function MapHighlight:Select(points, expectedMapID, metadata)
    self:Clear()
    local adapter = FQD.Database
    if type(expectedMapID) ~= "number" or not adapter
        or type(adapter.GetWorldCoordinates) ~= "function"
        or type(adapter.GetMapCoordinates) ~= "function" then return false end
    if not FQD.ObjectiveAreaService or not overlay() then return false end
    local seen, source, conversionFailures, direct = {}, points or {}, 0, 0
    local step = #source > MAX_POINTS and (#source / MAX_POINTS) or 1
    local cursor = 1
    while cursor <= #source and #self.points < MAX_POINTS do
        local point = source[math.floor(cursor)]
        local uiMapID = FQD.Navigation:UiMapForArea(point.areaID)
        local x, y = tonumber(point.x), tonumber(point.y)
        local key = uiMapID and x and y and string.format("%d:%.3f:%.3f", uiMapID, x, y)
        if key and not seen[key] then
            local ok, worldX, worldY, instance
            if uiMapID ~= expectedMapID then
                ok, worldX, worldY, instance = pcall(adapter.GetWorldCoordinates, adapter,
                    x / 100, y / 100, uiMapID)
            end
            if uiMapID == expectedMapID or (ok and worldX and worldY and instance) then
                seen[key] = true
                if uiMapID == expectedMapID then direct = direct + 1 end
                self.points[#self.points + 1] = {
                    mapID=uiMapID, mapX=x / 100, mapY=y / 100,
                    worldX=worldX, worldY=worldY, instance=instance,
                }
            else
                conversionFailures = conversionFailures + 1
            end
        end
        cursor = cursor + step
    end
    if FQD.Debug then
        FQD.Debug:Navigation("select", {expectedMap=expectedMapID, input=#source,
            accepted=#self.points, direct=direct, conversionFailures=conversionFailures})
    end
    if #self.points == 0 then return false end
    self.metadata = {
        questTitle=metadata and metadata.questTitle,
        objectiveTitle=metadata and metadata.objectiveTitle,
        forceHalo=metadata and metadata.forceHalo == true,
    }
    self.expectedMapID = expectedMapID
    self.pendingUntil = (GetTime and GetTime() or 0) + OPEN_GRACE
    watcher():SetScript("OnUpdate", function(_, elapsed) MapHighlight:Update(elapsed) end)
    return true
end
