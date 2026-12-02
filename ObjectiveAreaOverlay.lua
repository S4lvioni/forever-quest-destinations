local _, FQD = ...

local Overlay = {pools={fill={}, contour={}, point={}, halo={}}, used={}, active={}, phase=0}
FQD.ObjectiveAreaOverlay = Overlay

local BLUE = {.12, .48, 1}
local LIMITS = {fill=360, contour=640, point=160, halo=160}
-- Forever's map canvas content starts around 2000. Questie routes use 2015 and icons 2016+.
-- Keep FQD geometry visible above the map while remaining below every Questie interaction layer.
local MAP_LEVEL = {fill=2013, contour=2014, point=2014, halo=2014}

local function textureFrame(kind)
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:EnableMouse(false)
    frame.kind = kind
    frame.texture = frame:CreateTexture(nil, "OVERLAY")
    frame.texture:SetAllPoints()
    frame.texture:SetColorTexture(BLUE[1], BLUE[2], BLUE[3], kind == "fill" and .18 or .72)
    frame:Hide()
    return frame
end

local function acquire(self, kind, canvas)
    local index = (self.used[kind] or 0) + 1
    if index > LIMITS[kind] then return nil end
    self.used[kind] = index
    local frame = self.pools[kind][index]
    if not frame then
        frame = textureFrame(kind)
        self.pools[kind][index] = frame
    end
    frame:SetParent(canvas)
    if frame.SetFixedFrameLevel then frame:SetFixedFrameLevel(false) end
    frame:SetFrameLevel(math.max(MAP_LEVEL[kind], canvas:GetFrameLevel() + (kind == "fill" and 1 or 2)))
    if frame.SetFixedFrameLevel then frame:SetFixedFrameLevel(true) end
    frame:Show()
    self.active[#self.active + 1] = frame
    return frame
end

function Overlay:Clear()
    for _, pool in pairs(self.pools) do
        for _, frame in ipairs(pool) do
            frame:Hide()
            frame:ClearAllPoints()
        end
    end
    self.used, self.active, self.halos = {}, {}, {}
    self.renderKey = nil
end

local function place(frame, canvas, width, height, x, y, w, h)
    frame:ClearAllPoints()
    frame:SetSize(math.max(1, w), math.max(1, h))
    frame:SetPoint("CENTER", canvas, "TOPLEFT", x * width, -y * height)
end

local function contour(self, canvas, width, height, polygon)
    for index, a in ipairs(polygon) do
        local b = polygon[index % #polygon + 1]
        local dx, dy = (b.x - a.x) * width, (b.y - a.y) * height
        local length = math.sqrt(dx * dx + dy * dy)
        local steps = math.max(1, math.ceil(length / 4))
        for step = 0, steps - 1 do
            local t = step / steps
            local frame = acquire(self, "contour", canvas)
            if not frame then return end
            place(frame, canvas, width, height, a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, 5, 5)
        end
    end
end

local function drawHalo(self, canvas, width, height, x, y, scale)
    local radius, segments = 18 / scale, 28
    for index = 1, segments do
        local angle = (index - 1) * math.pi * 2 / segments
        local frame = acquire(self, "halo", canvas)
        if not frame then break end
        place(frame, canvas, width, height, x + math.cos(angle) * radius / width,
            y + math.sin(angle) * radius / height, 4 / scale, 4 / scale)
        self.halos[#self.halos + 1] = frame
    end
end

function Overlay:Render(canvas, geometry, metadata, width, height, scale)
    self:Clear()
    if not canvas or not geometry then return end
    width, height = width or canvas:GetWidth(), height or canvas:GetHeight()
    if not width or not height or width <= 0 or height <= 0 then return end
    scale = math.max(.01, scale or 1)
    self.renderKey = geometry.key

    for _, shape in ipairs(geometry.shapes or {}) do
        if shape.kind == "area" then
            for _, span in ipairs(shape.spans or {}) do
                local frame = acquire(self, "fill", canvas)
                if not frame then break end
                place(frame, canvas, width, height, (span.x1 + span.x2) / 2, span.y,
                    (span.x2 - span.x1) * width, span.h * height)
            end
            contour(self, canvas, width, height, shape.polygon)
        else
            local kind = shape.kind == "halo" and "halo" or "point"
            if kind == "halo" then
                drawHalo(self, canvas, width, height, shape.x, shape.y, scale)
            else
                local frame = acquire(self, kind, canvas)
                if not frame then break end
                place(frame, canvas, width, height, shape.x, shape.y, 9 / scale, 9 / scale)
            end
        end
    end
end

function Overlay:Pulse(elapsed)
    if not self.halos or #self.halos == 0 then return end
    self.phase = (self.phase + (elapsed or 0) * 2.2) % 1
    local pulse = .5 - .5 * math.cos(self.phase * math.pi * 2)
    for _, frame in ipairs(self.halos) do
        frame.texture:SetAlpha(.5 + .45 * pulse)
    end
end

function Overlay:ActiveFrames()
    return self.active
end

