-- Shared entry point for the single GW4X addon.
GW4X = GW4X or {}
if SERVER then
    for _, name in ipairs({"sh_locale", "sh_labels", "sh_audio", "sh_audio_map"}) do AddCSLuaFile("gw4x/" .. name .. ".lua") end
end
include("gw4x/sh_labels.lua")
include("gw4x/sh_locale.lua")
include("gw4x/sh_audio.lua")
if CLIENT then
    if GW4X.RestoreLivePresentation then GW4X.RestoreLivePresentation() end
    local suppressed = {}
    local function suppress(target, key)
        if not target then return end
        for _, entry in ipairs(suppressed) do
            if entry.target == target and entry.key == key then return end
        end
        local silent = function() end
        suppressed[#suppressed+1] = {target=target,key=key,original=rawget(target,key),silent=silent}
        target[key] = silent
    end

    function GW4X.RestoreLivePresentation()
        for _, entry in ipairs(suppressed) do
            if entry.target[entry.key] == entry.silent then entry.target[entry.key] = entry.original end
        end
        suppressed = {}
    end

    function GW4X.IsDisoriented(ply)
        local now = CurTime()
        return IsValid(ply) and ply:Alive() and (ply:GetNW2Float("GW4X_FlashUntil", 0) > now
            or ply:GetNW2Float("GW4X_StunnedUntil", 0) > now)
    end

    function GW4X.CombatHUDHidden(allowRemote)
        local ply = LocalPlayer()
        if not IsValid(ply) or not ply:Alive() or CoDHUD and CoDHUD.InReplay then return false end
        local streaks = GW4X.Killstreaks
        return GW4X.IsDisoriented(ply) or not allowRemote and streaks and streaks.ActiveOptics
            and IsValid(streaks.ActiveOptics())
    end

    local mode
    local scopeHooks = {{"RenderScene","MWC_DualRender"},
        {"RenderScreenspaceEffects","MWC_Scope2D"},{"HUDPaintBackground","MWC_Scope2D"}}
    function GW4X.UpdateLivePresentation()
        local replay, streaks = GW4X.Killcam, GW4X.Killstreaks
        local ply = LocalPlayer()
        local camera = replay and replay.GetSession and replay.GetSession()
            or streaks and streaks.ActiveOptics and IsValid(streaks.ActiveOptics())
        local desired = camera and "camera" or GW4X.IsDisoriented(ply) and "hud" or nil
        if mode ~= desired then
            GW4X.RestoreLivePresentation()
            mode = desired
        end
        if not mode or not IsValid(ply) then return end

        local weapon = ply:GetActiveWeapon()
        if IsValid(weapon) then
            suppress(weapon:GetTable(),"DrawHUD")
            if mode == "camera" then
                local vm = replay and replay.IsModernWarfareWeapon and replay.IsModernWarfareWeapon(weapon)
                    and weapon.GetViewModel and weapon:GetViewModel() or ply:GetViewModel()
                if IsValid(vm) then suppress(vm:GetTable(),"RenderOverride") end
            end
        end
        local hooks = hook.GetTable()
        for _, entry in ipairs(scopeHooks) do
            local event = hooks[entry[1]]
            if event and event[entry[2]] then suppress(event,entry[2]) end
        end
    end

    hook.Add("Think", "GW4X.LivePresentation", GW4X.UpdateLivePresentation)
    hook.Add("ShutDown", "GW4X.LivePresentation", GW4X.RestoreLivePresentation)
    hook.Add("HUDShouldDraw", "GW4X.CombatHUD", function(name)
        if name == "GW4XCallsignCard" and not GW4X.CombatHUDHidden(true) then return end
        if name ~= "CHudGMod" and GW4X.CombatHUDHidden() then return false end
    end)
end
if SERVER then
    for _,lang in ipairs(select(2,file.Find("resource/localization/*","GAME"))) do
        for _,name in ipairs(file.Find("resource/localization/"..lang.."/*.properties","GAME")) do
            if string.StartWith(name,"gw4x")or string.StartWith(name,"codhud")then
                resource.AddSingleFile("resource/localization/"..lang.."/"..name)
            end
        end
    end
    for _,name in ipairs(file.Find("resource/fonts/*.ttf","GAME"))do resource.AddSingleFile("resource/fonts/"..name)end
    for _,name in ipairs(file.Find("sound/gw4x/audio/*.wav","GAME"))do resource.AddSingleFile("sound/gw4x/audio/"..name)end
    resource.AddSingleFile("sound/gw4x/silent/weapon_cycle.wav")
    resource.AddSingleFile("sound/gw4x/callsigns/mp_cardslide_v6.wav")
    for _,name in ipairs({"headshot","falling","crush","impale"}) do resource.AddSingleFile("materials/gw4x/deaths/death_"..name..".png") end
    for _,path in ipairs({"materials/mw2/icons/killcamindicator_english.png", "materials/gw4x/killcam/killcam_blurred.png", "materials/gw4x/pausemenu/hud_weaponbar_line.png"})do resource.AddSingleFile(path)end
end
