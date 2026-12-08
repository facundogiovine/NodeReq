local _, ns = ...

local locale = GetLocale()
local byName = {}
for _, node in ipairs(ns.Nodes) do
    byName[node.enUS] = node
    byName[node.es] = node
end

local HOVER_PIXELS = 16
local STACK_PIXELS = 4
local GATHER_TYPES = { "Mining", "Herb Gathering" }

local function ProfessionName(prof)
    local names = ns.Professions[prof]
    return names[locale] or names.enUS
end

local function PlayerSkill(prof)
    local wanted = ns.Professions[prof].skillLine
    local prof1, prof2 = GetProfessions()
    for _, index in ipairs({ prof1 or 0, prof2 or 0 }) do
        if index > 0 then
            local _, _, rank, _, _, _, skillLine = GetProfessionInfo(index)
            if skillLine == wanted then
                return rank
            end
        end
    end
    return nil
end

-- Classic gathering difficulty colors
local function SkillColor(have, need)
    if not have or have < need then
        return 1, 0.1, 0.1
    elseif have < need + 25 then
        return 1, 0.5, 0.25
    elseif have < need + 50 then
        return 1, 1, 0
    elseif have < need + 100 then
        return 0.25, 0.75, 0.25
    end
    return 0.5, 0.5, 0.5
end

local function Clean(text)
    text = text:gsub("|T.-|t", ""):gsub("|A.-|a", "")
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    return strtrim(text)
end

local function AddHit(found, seen, name)
    local node = byName[name]
    if node and not seen[name] then
        seen[name] = true
        found[#found + 1] = { name = name, node = node }
    end
end

-- Nodes named in readable lines
local function NodesInText(tooltip)
    local found, seen = {}, {}
    for i = 1, tooltip:NumLines() do
        local line = _G[tooltip:GetName() .. "TextLeft" .. i]
        local text = line and line:GetText()
        if text and not (issecretvalue and issecretvalue(text)) then
            for part in text:gmatch("[^\n]+") do
                AddHit(found, seen, Clean(part))
            end
        end
    end
    return found
end

local function GatherMate()
    local ace = LibStub and LibStub("AceAddon-3.0", true)
    return ace and ace:GetAddon("GatherMate2", true)
end

-- GatherMate2 nodes under the cursor
local function NodesOnMinimap()
    local found, seen = {}, {}
    local gm = GatherMate()
    if not gm or not gm.HBD then
        return found
    end
    local hbd = gm.HBD
    local zone = hbd:GetPlayerZone()
    local px, py, instance = hbd:GetPlayerWorldPosition()
    if not zone or not px then
        return found
    end
    local zx, zy = hbd:GetZoneCoordinatesFromWorldInstance(px, py, instance, zone)
    if not zx then
        return found
    end
    local nearest = math.huge
    local candidates = {}

    local mapRadius = C_Minimap.GetViewRadius()
    local halfW, halfH = Minimap:GetWidth() / 2, Minimap:GetHeight() / 2
    local scale = Minimap:GetEffectiveScale()
    local cx, cy = GetCursorPosition()
    local mx, my = Minimap:GetCenter()
    local cursorX, cursorY = cx / scale - mx, cy / scale - my

    local facing = C_CVar.GetCVar("rotateMinimap") == "1" and GetPlayerFacing()
    local sin, cos = facing and math.sin(facing), facing and math.cos(facing)

    for _, dbType in ipairs(GATHER_TYPES) do
        for coord, nodeID in gm:FindNearbyNode(zone, zx, zy, dbType, mapRadius, true) do
            local nx, ny = gm:DecodeLoc(coord)
            local wx, wy = hbd:GetWorldCoordinatesFromZone(nx, ny, zone)
            if wx then
                -- Same placement math as GatherMate2
                local dx, dy = px - wx, py - wy
                if facing then
                    dx, dy = dx * cos - dy * sin, dx * sin + dy * cos
                end
                local pinX = dx / mapRadius * halfW
                local pinY = -dy / mapRadius * halfH
                local dist = math.sqrt((pinX - cursorX) ^ 2 + (pinY - cursorY) ^ 2)
                nearest = math.min(nearest, dist)
                if dist <= HOVER_PIXELS then
                    candidates[#candidates + 1] = { dist = dist, name = gm:GetNameForNode(dbType, nodeID) }
                end
            end
        end
    end
    -- Closest node, plus stacked ones
    for _, c in ipairs(candidates) do
        if c.dist <= nearest + STACK_PIXELS then
            AddHit(found, seen, c.name)
        end
    end
    return found
end

local function Annotate(tooltip)
    local onMinimap = Minimap:IsMouseOver()
    local found = onMinimap and NodesOnMinimap() or NodesInText(tooltip)
    if #found == 0 then
        return
    end
    for _, hit in ipairs(found) do
        local node = hit.node
        local have = PlayerSkill(node.prof)
        local text = tostring(node.level)
        if (have or 0) < node.level then
            text = (have or 0) .. "/" .. node.level
        end
        if onMinimap or #found > 1 then
            text = hit.name .. ": " .. text
        end
        tooltip:AddLine(text, SkillColor(have, node.level))
    end
    tooltip:Show()
end

local annotated = false

GameTooltip:HookScript("OnTooltipCleared", function()
    annotated = false
end)
GameTooltip:HookScript("OnHide", function()
    annotated = false
end)

-- Minimap rewrites its tooltip often
hooksecurefunc(GameTooltip, "SetText", function(tooltip)
    if IsShiftKeyDown() and Minimap:IsMouseOver() then
        annotated = true
        Annotate(tooltip)
    end
end)

-- Covers world, minimap, late Shift
local watcher = CreateFrame("Frame")
watcher:SetScript("OnUpdate", function()
    if annotated or not IsShiftKeyDown() or not GameTooltip:IsShown() then
        return
    end
    annotated = true
    Annotate(GameTooltip)
end)
