---- [ CLIENT VOICECHAT ] ----

local activeSpeakers = {}

hook.Add("PlayerStartVoice", "CoDHUD_VoiceStart", function(ply)
    activeSpeakers[ply] = true
end)

hook.Add("PlayerEndVoice", "CoDHUD_VoiceEnd", function(ply)
    activeSpeakers[ply] = nil
end)

hook.Add("HUDPaint", "CoDHUD_DrawVoiceChat", function()
 if GW4X and GW4X.CombatHUDHidden and GW4X.CombatHUDHidden() then return end
    if CoDHUD.InReplay then return end
	if GW4X and GW4X.CODPauseMenu and GW4X.CODPauseMenu.IsOpen and GW4X.CODPauseMenu.IsOpen() then return end
	if (not GetConVar("codhud_enable_chat"):GetBool()) or GetConVar("codhud_quickdisable_hud"):GetBool() then return end
    local hud = CoDHUD[CoDHUD_GetHUDType()]
    if not hud or not hud.VoiceChat then return end

    local listener, yOffset = LocalPlayer(), 0
    if activeSpeakers[listener] and IsValid(listener) then hud.VoiceChat(0, listener, true) end
    for ply in pairs(activeSpeakers) do
        if not IsValid(ply) then
            activeSpeakers[ply] = nil
        elseif ply ~= listener and not ply:IsMuted() then
            yOffset = hud.VoiceChat(yOffset, ply, false) or yOffset
        end
    end
end)

timer.Create("CoDHUD_VoiceKiller", 1, 0, function()
    if IsValid(g_VoicePanelList) then
        g_VoicePanelList:SetVisible(false)
        g_VoicePanelList:SetAlpha(0)
    end
end)

hook.Add("HUDShouldDraw", "CoDHUD_HideVoiceHUD", function(name)
	if (not GetConVar("codhud_enable_chat"):GetBool()) or GetConVar("codhud_quickdisable_hud"):GetBool() then return end
    if name == "CHudVoiceStatus" then return false end
end)
