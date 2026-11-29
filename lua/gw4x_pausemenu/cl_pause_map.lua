GW4X = GW4X or {}
if CLIENT then GW4X.CreateFont = GW4X.CreateFont or surface.CreateFont end
if SERVER then return end
GW4X = GW4X or {}
local M = {}
GW4X.PauseMap = M
local fonts = {}
local function font(size, heading)
    size = math.max(12, math.floor(size))
    local name = "GW4XPauseMap_" .. (heading and "Heading" or "Body") .. size
    if not fonts[name] then
        GW4X.CreateFont(name, {font = heading and "BankGothic Md BT" or "Conduit ITC", size = size, weight = 400, antialias = true})
        fonts[name] = true
    end
    return name
end
local function phrase(english)
    return GW4X.Translate and GW4X.Translate("gw4x.pause",english) or GW4X.Text and GW4X.Text(english) or english
end
function M.Objective()
    local mode = _G.CoDHUD_RoundActiveCL and _G.CoDHUD_ActiveGamemodeCL or nil
    if not mode then local cv = GetConVar("codhud_selected_gamemode") mode = cv and cv:GetString() or "war" end
    local data = CoDHUD and CoDHUD.Gamemodes and CoDHUD.Gamemodes.mw2
    local key = data and data.Names and data.Names[mode]
    local title = key and language.GetPhrase(key) or phrase(mode == "dm" and "Free-for-All" or "Team Deathmatch")
    local score = GetConVar("codhud_score_limit")
    local limit = score and score:GetInt() or 0
    local text = phrase(mode == "dm" and "Gain points by eliminating other players." or "Gain points by eliminating enemy players.")
    if limit > 0 then
        local goal = mode == "dm" and phrase("First player to %s wins.") or phrase("First team to %s wins.")
        text = text .. " " .. string.format(goal, tostring(limit * 100))
    end
    return title, text
end
local function wrapped(text, bodyFont, width)
    surface.SetFont(bodyFont)
    local lines, line = {}, ""
    for word in text:gmatch("%S+") do
        local trial = line == "" and word or line .. " " .. word
        if surface.GetTextSize(trial) > width and line ~= "" then lines[#lines+1], line = line, word else line = trial end
    end
    lines[#lines+1] = line
    return table.concat(lines, "\n")
end
function M.Create(parent, objective, teamPicker)
    local panel = vgui.Create("DPanel", parent)
    panel:SetSize(parent:GetWide(), parent:GetTall())
    panel:SetMouseInputEnabled(false)
    panel:SetKeyboardInputEnabled(false)
    panel:SetZPos(9)
    panel.Paint = function(_, width, height)
        local scale = math.min(width/1920, height/1080)
        local x, y, size, titleHeight = width*0.6203125, height*0.3564815, height*0.5, height/24
        local map = GW4X.TacticalMap
        surface.SetDrawColor(0, 0, 0, 110)
        surface.DrawRect(x, y-titleHeight, size, titleHeight)
        local name = map and map.MapName and map.MapName() or string.NiceName(game.GetMap():gsub("^gm_", ""):gsub("_", " "))
        draw.SimpleText(name, font(34*scale, true), x+8*scale, y-titleHeight*0.5,
            Color(250,250,247), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        if map then
            map.Draw(x,y,size,size,{full=true,player=LocalPlayer(),alpha=185})
        end
        surface.SetDrawColor(224,229,218,185)
        surface.DrawOutlinedRect(x,y,size,size,math.max(1,scale))
        if objective then
            local title, text = M.Objective()
            draw.SimpleText(title, font(34*scale,true), width*0.611, height*0.0917, Color(248,248,245), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            local bodyFont = font(34*scale)
            draw.DrawText(wrapped(text,bodyFont,width*0.32),bodyFont,width*0.611,height*0.139,
                Color(235,237,232),TEXT_ALIGN_LEFT)
        end
    end
    return panel
end
return M
