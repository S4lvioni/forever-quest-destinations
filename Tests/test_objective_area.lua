local failures = 0
local function check(value, label)
    if not value then failures = failures + 1; io.stderr:write(label .. "\n") end
end
local function equal(actual, expected, label)
    check(actual == expected, label .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

local FQD = {}
assert(loadfile("ForeverQuestDestinations/ObjectiveAreaService.lua"))("ForeverQuestDestinations", FQD)
local service = FQD.ObjectiveAreaService

local twoCamps = {
    {x=.10,y=.10},{x=.12,y=.10},{x=.12,y=.12},{x=.10,y=.12},{x=.11,y=.115},
    {x=.72,y=.72},{x=.74,y=.72},{x=.74,y=.74},{x=.72,y=.74},{x=.73,y=.735},
}
local geometry = service:Build(twoCamps, 1, {aspect=1})
equal(#geometry.shapes, 2, "distant camps remain separate")
equal(geometry.shapes[1].kind, "area", "first reliable cluster becomes an area")
equal(geometry.shapes[2].kind, "area", "second reliable cluster becomes an area")
check(#geometry.shapes[1].polygon >= 8, "area contour is smoothed")
check(#geometry.shapes[1].spans > 0, "area has translucent fill spans")

local cached = service:Build(twoCamps, 1, {aspect=1})
equal(cached, geometry, "geometry cache reuses an identical selection")

local fourCamps = {}
for _, center in ipairs({{.12,.18},{.38,.72},{.68,.22},{.84,.76}}) do
    for _, offset in ipairs({{-.02,-.02},{.02,-.02},{.02,.02},{-.02,.02},{0,0}}) do
        fourCamps[#fourCamps + 1] = {x=center[1] + offset[1], y=center[2] + offset[2]}
    end
end
geometry = service:Build(fourCamps, 1, {aspect=1})
equal(#geometry.shapes, 4, "four separated farm concentrations remain four areas")
for index = 1, 4 do equal(geometry.shapes[index].kind, "area", "farm concentration " .. index .. " is filled") end

geometry = service:Build({{x=.25,y=.35}}, 1, {aspect=1})
equal(#geometry.shapes, 1, "single location creates one shape")
equal(geometry.shapes[1].kind, "halo", "single location uses a halo")

geometry = service:Build({{x=.25,y=.35},{x=.27,y=.36},{x=.26,y=.38}}, 1, {aspect=1})
equal(#geometry.shapes, 3, "insufficient geometry preserves its points")
equal(geometry.shapes[1].kind, "point", "insufficient geometry uses point fallback")

geometry = service:Build(twoCamps, 1, {aspect=1, forceHalo=true})
equal(#geometry.shapes, #twoCamps, "NPC or delivery mode does not invent an area")
equal(geometry.shapes[1].kind, "halo", "forced point mode uses halos")

local elongated = {}
for x = .10, .34, .04 do
    elongated[#elongated + 1] = {x=x, y=.30}
    elongated[#elongated + 1] = {x=x, y=.34}
end
geometry = service:Build(elongated, 1, {aspect=1})
equal(#geometry.shapes, 1, "locally connected elongated farm stays together")
equal(geometry.shapes[1].kind, "area", "connected farm becomes one filled area")
check(geometry.shapes[1].polygon[1].x < .10 or geometry.shapes[1].polygon[1].y < .30,
    "area receives visual padding beyond raw spawn hull")

if failures > 0 then os.exit(1) end
print("objective area geometry tests: OK")
