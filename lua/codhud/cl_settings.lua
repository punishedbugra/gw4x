---- [ CLIENT PREFERENCES: UI LIVES IN GW4X PAUSE MENU ] ----

-- [[ CLIENT CONVARS ]]
CreateClientConVar("codhud_quickdisable_hud", "0", true, false, "Quickly disable all HUD options.")
CreateClientConVar("codhud_quickdisable_audio", "0", true, false, "Quickly disable all Audio options.")

CreateClientConVar("codhud_enable_announcer", "1", true, false, "Enable or disable the announcer voices.")
CreateClientConVar("codhud_enable_announcer_english", "0", true, false, "Force the announcer voice to use English ones, regardless of language.")
CreateClientConVar("codhud_enable_music", "1", true, false, "Enable or disable the end-game music.")
CreateClientConVar("codhud_enable_suspense", "1", true, false, "Enable or disable the ambient music.")

CreateClientConVar("codhud_enable_medals", "1", true, false, "Enable or disable Kill Medals.")
CreateClientConVar("codhud_enable_minimap", "1", true, false, "Enable or disable the Minimap.")
CreateClientConVar("codhud_enable_medal_faster", "0", true, false, "Enable or disable Kill Medals moving by faster if there's many queued up at once.")
CreateClientConVar("codhud_enable_scorebar", "1", true, false, "Enable or disable the Scorebar.")
CreateClientConVar("codhud_enable_hitmarker", "1", true, false, "Enable or disable the Hitmarker.")
CreateClientConVar("codhud_enable_xp", "1", true, false, "Enable or disable XP text.")
CreateClientConVar("codhud_enable_killfeed", "1", true, false, "Enable or disable the Kill Feed.")
CreateClientConVar("gw4x_killstreak_feed", "0", true, false, "Show killstreak call-ins and expiration messages in the kill feed.")
CreateClientConVar("codhud_enable_weaponinfo", "1", true, false, "Enable or disable the Weapon Info and Compass.")
CreateClientConVar("codhud_enable_prompts", "1", true, false, "Enable or disable Weapon Prompts.")
CreateClientConVar("codhud_enable_chat", "1", true, false, "Enable or disable the Chat.")
CreateClientConVar("codhud_enable_headers", "1", true, false, "Enable or disable Header notifications.")
CreateClientConVar("codhud_enable_scoreboard", "1", true, false, "Enable or disable the Scoreboard.")

CreateClientConVar("codhud_enable_subtitles", "0", true, false, "Enable or disable Subtitles.")
CreateClientConVar("codhud_enable_subtitles_callsign", "1", true, false, "Enable or disable the callsign for the subtitles.")
CreateClientConVar("codhud_enable_subtitles_callsign_alignment", "0", true, false, "0 = Callsign is to the left of the text. 1 = Above.")

CreateClientConVar("codhud_enable_iff", "1", true, false, "Enable/Disable target identification labels")
CreateClientConVar("codhud_enable_deathicon", "1", true, false, "Show death icon when a friendly dies")

CreateClientConVar("codhud_enable_outlinedtext", "0", true, false, "Enable or disable outlines on certain HUD texts.")

CreateClientConVar("codhud_scale", 1, true, false, "What scale all of the CoD HUD elements should be in.")

-- Menu presentation preferences are edited through gw4x_pausemenu.
CreateClientConVar("codhud_menu_sounds", "1", true, false, "Enable interface sounds.")
CreateClientConVar("codhud_menu_music", "1", true, false, "Enable menu music.")

CoDHUD.RestrictFactions = 1
net.Receive("CoDHUD_RestrictFactionsSync", function()
    CoDHUD.RestrictFactions = net.ReadUInt(2)
end)

-- Remove legacy entry points during auto-refresh as well as on clean startup.
hook.Remove("PopulateToolMenu", "CoDHUD_SETTINGSMenu")
concommand.Remove("codhud_openmenu")
list.RemoveEntry("DesktopWindows", "CoDHUDMenu")
if CoDHUDMenu then
    for _, panel in ipairs(CoDHUDMenu.OpenMenuFrames or {}) do
        if IsValid(panel) then panel:Remove() end
    end
    if CoDHUDMenu.StopMusic then CoDHUDMenu.StopMusic() end
end
CoDHUDMenu = nil
