local _, FQD = ...

local Service = {cache={}, cacheOrder={}}
FQD.ObjectiveAreaService = Service

local LINK_DISTANCE = .085
local MIN_AREA_POINTS = 4
local MIN_POLYGON_AREA = .00012
local AREA_PADDING = .012
local SCAN_ROWS = 18
local CACHE_LIMIT = 24

local function distance2(a, b, aspect)
    local dx, dy = (a.x - b.x) * aspect, a.y - b.y
    return dx * dx + dy * dy
end

local function normalizedPoints(points)
    local result, seen = {}, {}
    for _, point in ipairs(points or {}) do
        local x, y = tonumber(point.x), tonumber(point.y)
        if x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
            local key = string.format("%.5f:%.5f", x, y)
            if not seen[key] then
                seen[key] = true
                result[#result + 1] = {x=x, y=y}
            end
        end
    end
    table.sort(result, function(a, b)
        if a.x ~= b.x then return a.x < b.x end
        return a.y < b.y
    end)
    return result
end

local function clustersOf(points, aspect)
    local clusters, visited, limit2 = {}, {}, LINK_DISTANCE * LINK_DISTANCE
    for start = 1, #points do
        if not visited[start] then
            local cluster, queue = {}, {start}
            visited[start] = true
            local head = 1
            while queue[head] do
                local index = queue[head]
                head = head + 1
                cluster[#cluster + 1] = points[index]
                for candidate = 1, #points do
                    if not visited[candidate] and distance2(points[index], points[candidate], aspect) <= limit2 then
                        visited[candidate] = true
                        queue[#queue + 1] = candidate
                    end
                end
            end
            table.sort(cluster, function(a, b)
                if a.x ~= b.x then return a.x < b.x end
                return a.y < b.y
            end)
            clusters[#clusters + 1] = cluster
        end
    end
    return clusters
end

local function cross(o, a, b)
    return (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x)
end

local function convexHull(points)
    if #points < 3 then return nil end
    local lower, upper = {}, {}
    for _, point in ipairs(points) do
        while #lower >= 2 and cross(lower[#lower - 1], lower[#lower], point) <= 0 do
            lower[#lower] = nil
        end
        lower[#lower + 1] = point
    end
    for index = #points, 1, -1 do
        local point = points[index]
        while #upper >= 2 and cross(upper[#upper - 1], upper[#upper], point) <= 0 do
            upper[#upper] = nil
        end
        upper[#upper + 1] = point
    end
    lower[#lower], upper[#upper] = nil, nil
    for _, point in ipairs(upper) do lower[#lower + 1] = point end
    return #lower >= 3 and lower or nil
end

local function polygonArea(polygon)
    local sum = 0
    for index, point in ipairs(polygon) do
        local nextPoint = polygon[index % #polygon + 1]
        sum = sum + point.x * nextPoint.y - nextPoint.x * point.y
    end
    return math.abs(sum) * .5
end

local function smoothPolygon(polygon)
    local current = polygon
    for _ = 1, 2 do
        local nextPolygon = {}
        for index, point in ipairs(current) do
            local nextPoint = current[index % #current + 1]
            nextPolygon[#nextPolygon + 1] = {x=.75 * point.x + .25 * nextPoint.x, y=.75 * point.y + .25 * nextPoint.y}
            nextPolygon[#nextPolygon + 1] = {x=.25 * point.x + .75 * nextPoint.x, y=.25 * point.y + .75 * nextPoint.y}
        end
        current = nextPolygon
    end
    return current
end

local function expandPolygon(polygon, aspect)
    local cx, cy = 0, 0
    for _, point in ipairs(polygon) do cx, cy = cx + point.x, cy + point.y end
    cx, cy = cx / #polygon, cy / #polygon
    local expanded = {}
    for _, point in ipairs(polygon) do
        local dx, dy = (point.x - cx) * aspect, point.y - cy
        local length = math.sqrt(dx * dx + dy * dy)
        local scale = length > 0 and (length + AREA_PADDING) / length or 1
        expanded[#expanded + 1] = {
            x=math.max(0, math.min(1, cx + (point.x - cx) * scale)),
            y=math.max(0, math.min(1, cy + (point.y - cy) * scale)),
        }
    end
    return expanded
end

local function scanSpans(polygon)
    local minY, maxY = 1, 0
    for _, point in ipairs(polygon) do
        minY, maxY = math.min(minY, point.y), math.max(maxY, point.y)
    end
    local height = maxY - minY
    if height <= 0 then return {} end
    local spans, rowHeight = {}, height / SCAN_ROWS
    for row = 1, SCAN_ROWS do
        local y = minY + (row - .5) * rowHeight
        local crossings = {}
        for index, a in ipairs(polygon) do
            local b = polygon[index % #polygon + 1]
            if (a.y <= y and b.y > y) or (b.y <= y and a.y > y) then
                crossings[#crossings + 1] = a.x + (y - a.y) * (b.x - a.x) / (b.y - a.y)
            end
        end
        table.sort(crossings)
        for index = 1, #crossings - 1, 2 do
            if crossings[index + 1] > crossings[index] then
                spans[#spans + 1] = {x1=crossings[index], x2=crossings[index + 1], y=y, h=rowHeight * 1.18}
            end
        end
    end
    return spans
end

local function signature(points, mapID, metadata, aspect)
    local parts = {tostring(mapID or "?"), string.format("%.3f", aspect), metadata and metadata.forceHalo and "h" or "a"}
    for _, point in ipairs(points) do parts[#parts + 1] = string.format("%.5f,%.5f", point.x, point.y) end
    return table.concat(parts, ":")
end

local function remember(self, key, value)
    self.cache[key] = value
    self.cacheOrder[#self.cacheOrder + 1] = key
    if #self.cacheOrder > CACHE_LIMIT then
        local old = table.remove(self.cacheOrder, 1)
        self.cache[old] = nil
    end
end

function Service:Build(points, mapID, metadata)
    local normalized = normalizedPoints(points)
    if #normalized == 0 then return {key="empty", shapes={}} end
    local aspect = math.max(.25, math.min(4, tonumber(metadata and metadata.aspect) or 1))
    local key = signature(normalized, mapID, metadata, aspect)
    if self.cache[key] then return self.cache[key] end

    local result = {key=key, shapes={}}
    if metadata and metadata.forceHalo then
        for _, point in ipairs(normalized) do result.shapes[#result.shapes + 1] = {kind="halo", x=point.x, y=point.y} end
    else
        for _, cluster in ipairs(clustersOf(normalized, aspect)) do
            local hull = #cluster >= MIN_AREA_POINTS and convexHull(cluster) or nil
            if hull and polygonArea(hull) >= MIN_POLYGON_AREA then
                local polygon = expandPolygon(smoothPolygon(hull), aspect)
                result.shapes[#result.shapes + 1] = {kind="area", polygon=polygon, spans=scanSpans(polygon), count=#cluster}
            else
                for _, point in ipairs(cluster) do
                    result.shapes[#result.shapes + 1] = {kind=#cluster == 1 and "halo" or "point", x=point.x, y=point.y}
                end
            end
        end
    end
    remember(self, key, result)
    return result
end

function Service:ClearCache()
    self.cache, self.cacheOrder = {}, {}
end

