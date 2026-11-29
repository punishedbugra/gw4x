CoDHUD = CoDHUD or {}
CoDHUD.Factions = CoDHUD.Factions or {}
CoDHUD.Gamemodes = CoDHUD.Gamemodes or {}

if CLIENT then
    CoDHUD.InReplay = GW4X and GW4X.Killcam and GW4X.Killcam.IsActive and GW4X.Killcam.IsActive() or false
    hook.Add("GW4XKillcamChanged", "CoDHUD.ReplayVisibility", function(active)
        CoDHUD.InReplay = active
    end)
end

function CoDHUD_GetHUDType()
    return "mw2"
end

local files = file.Find("codhud/*.lua", "LUA")
table.sort(files)

for _, fileName in ipairs(files) do
    local path = "codhud/" .. fileName

    if SERVER then
        AddCSLuaFile(path)
    end

    if SERVER and fileName:StartWith("sv_") then
        include(path)
    elseif CLIENT and fileName:StartWith("cl_") then
        include(path)
    elseif fileName:StartWith("sh_") then
        include(path)
    end
end

local mw2Path = "codhud/games/mw2.lua"
if SERVER then
    AddCSLuaFile(mw2Path)
    local voiceRoot = "sound/codhud/announcer/mw2/en/"
    local _, factions = file.Find(voiceRoot .. "*", "GAME")
    for _, faction in ipairs(factions) do
        local path = voiceRoot .. faction .. "/mp/"
        for _, clip in ipairs(file.Find(path .. "*.wav", "GAME")) do
            resource.AddSingleFile(path .. clip)
        end
    end
end
include(mw2Path)
