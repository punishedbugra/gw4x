-- MW Mechanics by Guy Montag, adapted for gw4x with permission.
IW4 = IW4 or {}

function IW4.PresentationBlocked()
    return CoDHUD and CoDHUD.InReplay
        or GW4X and GW4X.CODPauseMenu and GW4X.CODPauseMenu.IsOpen()
        or GW4X and GW4X.MenuScene and GW4X.MenuScene.IsActive()
end

local shared = {
    "sh_settings",
    "sh_core",
    "sh_debug",
    "sh_weapons",
    "sh_shock_data",
    "sh_shellshock",
    "sh_weapondrop",
    "sh_sprint",
    "sh_stance",
    "sh_walk",
    "sh_footstep_data",
    "sh_voice_data",
    "sh_footsteps",
    "sh_voice",
    "sh_impacts",
    "sh_explosions",
    "sh_slide",
    "sh_ladder",
    "sh_mantle_data",
    "sh_mantle",
    "sh_anim_data",
    "sh_anim",
    "sh_anim_pose",
    "sh_pmove",
    "sh_api",
    "sh_anim_hooks"
}
local clients = {
    "cl_input",
    "cl_view",
    "cl_blood",
    "cl_pain_audio",
    "cl_shock_noise",
    "cl_explosions",
    "cl_shock",
    "cl_indicators",
    "cl_anim",
    "cl_mantle_hint",
    "cl_stance"
}
local servers = {
    "sv_fall",
    "sv_health",
    "sv_indicators",
    "sv_knockback",
    "sv_weapondrop",
    "sv_anim"
}

local function path(name)
    return "iw4/" .. name .. ".lua"
end

for _, name in ipairs(shared) do
    if SERVER then AddCSLuaFile(path(name)) end
    include(path(name))
end

for _, name in ipairs(clients) do
    if SERVER then AddCSLuaFile(path(name)) else include(path(name)) end
end

if SERVER then
    for _, name in ipairs(servers) do include(path(name)) end
    local function addFolder(folder)
        local files, directories = file.Find(folder .. "*", "GAME")
        for _, fileName in ipairs(files or {}) do resource.AddSingleFile(folder .. fileName) end
        for _, directory in ipairs(directories or {}) do addFolder(folder .. directory .. "/") end
    end
    addFolder("sound/iw4/")
    addFolder("sound/cod/prone/")
    addFolder("materials/iw4/hud/")
    addFolder("materials/iw4/impacts/")
    for _, family in ipairs({"concrete", "glass", "metal", "wood", "sand"}) do
        local path = "materials/decals/" .. family .. "/shot"
        for index = 1, family == "sand" and 4 or 5 do
            resource.AddSingleFile(path .. index .. ".vmt")
            resource.AddSingleFile(path .. index .. "_subrect.vmt")
        end
    end
    for _, directory in ipairs({"","flesh/","bloodyflesh/"}) do
        for i = 1, directory == "" and 8 or 5 do
            local path="materials/decals/" .. directory .. "blood" .. i
            resource.AddSingleFile(path .. ".vmt")
            resource.AddSingleFile(path .. "_subrect.vmt")
        end
    end
    resource.AddSingleFile("materials/vgui/iw4/hint_mantle.png")
    addFolder("models/player/iw4/")
    for _, prefix in ipairs({"f", "m", "z"}) do
        for _, suffix in ipairs({"_anm.dx90.vtx", "_anm.mdl", "_anm.vvd", "_iw4.ani", "_iw4.mdl"}) do
            resource.AddSingleFile("models/" .. prefix .. suffix)
        end
    end
else
    hook.Add("Initialize", "GW4X.Movement.Utilities", function()
        hook.Remove("AddToolMenuCategories", "IW4_Settings")
        hook.Remove("PopulateToolMenu", "IW4_Settings")
    end)
end
